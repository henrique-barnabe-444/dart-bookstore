"""Salted PBKDF2 password hashing.

Why: the API checks credentials itself, so passwords are never stored or compared in
clear. Comparison is constant-time and an unknown user still burns one hash, so timing
does not reveal which usernames exist.
"""
import hashlib
import hmac
import secrets

ITERATIONS = 600_000  # OWASP guidance for PBKDF2-HMAC-SHA256
_DUMMY = f"{ITERATIONS}${'00' * 16}${'00' * 32}"


def _derive(password: str, salt: bytes, iterations: int) -> bytes:
    return hashlib.pbkdf2_hmac("sha256", password.encode(), salt, iterations)


def hash_password(password: str, iterations: int = ITERATIONS) -> str:
    """Return `iterations$salt$hash` (hex); the clear password is not kept."""
    salt = secrets.token_bytes(16)
    return f"{iterations}${salt.hex()}${_derive(password, salt, iterations).hex()}"


def verify_password(password: str, stored: str | None) -> bool:
    """Constant-time check; `stored=None` (unknown user) always fails at equal cost."""
    iterations, salt, digest = (stored or _DUMMY).split("$")
    candidate = _derive(password, bytes.fromhex(salt), int(iterations))
    return hmac.compare_digest(candidate, bytes.fromhex(digest)) and stored is not None
