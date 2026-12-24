#!/usr/bin/env bash
# Dev server: loopback only (SECURITY.md forbids 0.0.0.0). The Android emulator reaches
# the host's 127.0.0.1 through 10.0.2.2. Plain HTTP is a documented dev-only exception.
# Creates a random JWT secret on first run (.dev/, gitignored). Set DATABASE_URL to a
# PostgreSQL URL (postgresql+psycopg://...) to use Postgres; otherwise a local SQLite
# file in .dev/ is used so the demo runs without a database server.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .dev
[ -f .dev/jwt_secret ] || (umask 077; uv run python -c "import secrets; print(secrets.token_urlsafe(48))" > .dev/jwt_secret)

export JWT_SECRET="$(cat .dev/jwt_secret)"
export DATABASE_URL="${DATABASE_URL:-sqlite:///.dev/bookstore.db}"

exec uv run uvicorn app.main:app --host 127.0.0.1 --port 8000 "$@"
