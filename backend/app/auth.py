"""Registration, login and per-request authentication (HS256 JWT).

`POST /auth/register` and `POST /auth/login` return a short-lived JWT; every other
endpoint depends on `current_user`, which verifies signature, issuer and expiry and
loads the user server-side. Config from env only: `JWT_SECRET` (>= 32 chars).

Known gap vs SECURITY.md: no MFA and no external IdP (OIDC/SAML); acceptable for a
local capstone demo only. See README.
"""
import hashlib
import logging
import os
import time

import jwt
from fastapi import APIRouter, Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from . import models, passwords, schemas
from .database import get_db

logger = logging.getLogger("bookstore.auth")

ISSUER = "bookstore-api"
TOKEN_TTL = 2 * 3600
WELCOME_POINTS = 200
MAX_FAILURES = 5
LOCK_SECONDS = 300
_bearer = HTTPBearer(auto_error=False)
_failures: dict[str, tuple[int, float]] = {}  # username -> (count, locked_until)
router = APIRouter(prefix="/auth", tags=["auth"])


def _secret() -> str:
    """Signing secret from the environment; 503 (generic) if missing or weak."""
    secret = os.environ.get("JWT_SECRET", "")
    if len(secret) < 32:
        logger.error("JWT_SECRET missing or shorter than 32 characters")
        raise HTTPException(503, "Service unavailable")
    return secret


def _unauthorized() -> HTTPException:
    return HTTPException(401, "Invalid credentials", headers={"WWW-Authenticate": "Bearer"})


def _tag(key: str) -> str:
    """Short hash for logs so failed-login monitoring never records usernames."""
    return hashlib.sha256(key.encode()).hexdigest()[:8]


def _issue(user: models.User) -> schemas.TokenOut:
    now = int(time.time())
    token = jwt.encode(
        {"iss": ISSUER, "sub": str(user.id), "iat": now, "exp": now + TOKEN_TTL},
        _secret(),
        algorithm="HS256",
    )
    return schemas.TokenOut(access_token=token, expires_in=TOKEN_TTL)


@router.post("/register", response_model=schemas.TokenOut, status_code=201)
def register(body: schemas.RegisterIn, db: Session = Depends(get_db)):
    """Create a customer with welcome gift points and sign them in.

    Side effect: inserts a user row. 409 if the username is taken.
    """
    _secret()  # fail early if the server cannot sign tokens
    user = models.User(
        username=body.username,
        name=body.name,
        password=passwords.hash_password(body.password),
        gift_points=WELCOME_POINTS,
    )
    db.add(user)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "Username already taken") from None
    logger.info("user registered", extra={"user_tag": _tag(body.username)})
    return _issue(user)


@router.post("/login", response_model=schemas.TokenOut)
def login(body: schemas.LoginIn, db: Session = Depends(get_db)):
    """Exchange username + password for a JWT.

    Same generic 401 for unknown user, wrong password and locked account.
    Side effects: logs outcome by hashed tag; updates the in-memory lockout counter.
    """
    _secret()
    key = body.username.strip().lower()
    count, until = _failures.get(key, (0, 0.0))
    user = db.scalar(select(models.User).where(models.User.username == key))
    ok = passwords.verify_password(body.password, user.password if user else None)
    if until > time.time() or not ok:
        if len(_failures) > 1000:  # bound memory against random-username floods
            _failures.clear()
        count = 1 if until and until <= time.time() else count + 1
        _failures[key] = (count, time.time() + LOCK_SECONDS if count >= MAX_FAILURES else 0.0)
        logger.warning("login failed", extra={"user_tag": _tag(key), "count": count})
        raise _unauthorized()
    _failures.pop(key, None)
    logger.info("login succeeded", extra={"user_tag": _tag(key)})
    return _issue(user)


def current_user(
    cred: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: Session = Depends(get_db),
) -> models.User:
    """Verify the bearer token and return the user row; 401 on any failure.

    Authorization is always enforced here, never trusted from the client.
    """
    if cred is None:
        raise _unauthorized()
    try:
        claims = jwt.decode(
            cred.credentials,
            _secret(),
            algorithms=["HS256"],  # allowlist blocks alg=none / confusion attacks
            issuer=ISSUER,
            options={"require": ["exp", "iss", "sub"]},
        )
        user = db.get(models.User, int(claims["sub"]))
    except (jwt.PyJWTError, ValueError):
        raise _unauthorized() from None
    if user is None:
        raise _unauthorized()
    return user
