"""Write the OpenAPI spec to `openapi.json` (the capstone's API contract artifact).

Why: the spec is generated from the code so it can never drift; commit the result
when the API changes. Run from `backend/`: `uv run python scripts/export_openapi.py`.
"""
import json
import os
import sys
from pathlib import Path

os.environ.setdefault("DATABASE_URL", "sqlite://")  # no real DB is touched
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app.main import app  # noqa: E402

out = Path(__file__).resolve().parent.parent / "openapi.json"
out.write_text(json.dumps(app.openapi(), indent=2) + "\n")
print(f"wrote {out}")
