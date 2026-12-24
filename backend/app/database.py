"""Database engine and session factory.

`DATABASE_URL` selects the DB (PostgreSQL in real use, e.g. `postgresql+psycopg://...`;
`sqlite://` in tests). It comes from the environment so no credentials live in code.
"""
import os

from sqlalchemy import create_engine
from sqlalchemy.orm import DeclarativeBase, sessionmaker
from sqlalchemy.pool import StaticPool

DATABASE_URL = os.environ.get("DATABASE_URL", "sqlite:///./bookstore.db")

_kwargs: dict = {}
if DATABASE_URL.startswith("sqlite"):
    _kwargs["connect_args"] = {"check_same_thread": False}
    if DATABASE_URL in ("sqlite://", "sqlite:///:memory:"):
        _kwargs["poolclass"] = StaticPool  # one shared connection for the in-memory DB

engine = create_engine(DATABASE_URL, **_kwargs)
SessionLocal = sessionmaker(engine, expire_on_commit=False)


class Base(DeclarativeBase):
    """Declarative base for all ORM models."""


def get_db():
    """Yield a request-scoped session; always closed so connections return to the pool."""
    with SessionLocal() as db:
        yield db
