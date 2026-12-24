# AGENTS.md

This file provides guidance to agents when working with code in this repository.

## Layout
- `backend/` (Python 3.12, uv, FastAPI) and `mobile/` (Flutter) share only the REST contract: `backend/app/schemas.py` <-> `mobile/lib/models.dart` (`backend/openapi.json` is generated). Change both together.
- Run uv/pytest from `backend/`, flutter from `mobile/`. No root-level build.

## Commands
- Backend: `uv sync`, `scripts/run_dev.sh`, `uv run pytest`, single test: `uv run pytest tests/test_api.py::test_order_points_and_cancel`
- Mobile: `flutter analyze`, `flutter test`, single test: `flutter test test/widget_test.dart --plain-name "<name>"`
- Use `uv add` / `flutter pub add` for dependencies; there is no `requirements.txt`.

## Gotchas
- Python is pinned to 3.12 in `backend/.python-version`.
- Tests use `httpx2` (needed by `TestClient`). `tests/test_api.py` sets `DATABASE_URL=sqlite://` and `JWT_SECRET` before importing `app`; keep that order. The in-memory DB is shared across tests, so `signup()` uses unique usernames.
- The API returns 503 without `JWT_SECRET` (>= 32 chars); `scripts/run_dev.sh` creates one in `backend/.dev/` (gitignored). Never bind to `0.0.0.0`.
- `DATABASE_URL` selects the DB (`postgresql+psycopg://...` or SQLite). Postgres was not available when this was written, so it is untested.
- Gift-point value (`POINT_VALUE`, backend) is duplicated as `pointValue` in `mobile/lib/models.dart`; keep in sync.
- Android emulator reaches the host at `10.0.2.2`; override with `--dart-define=API_BASE=...`. Cleartext is allowed only in the debug build, only to `10.0.2.2`.
- `AppScope` is injected via `MaterialApp.builder` (above the Navigator) so pushed routes can use it; do not move it into `home`.
- UI talks to the backend only through `BookstoreApi` (`mobile/lib/api.dart`); tests inject `FakeApi`, never real HTTP.
- In widget tests a SnackBar can cover bottom buttons; use `_snackGone` before tapping them.
- Emulator: don't use `flutter emulators --launch` (black screen, System UI hangs on software GPU). Run `~/Library/Android/sdk/emulator/emulator -avd Medium_Phone_API_36 -gpu host` as a background process; wait for `sys.boot_completed`; never start two with the same AVD.
- Impeller is disabled in `AndroidManifest.xml` (black screen on arm64 emulator). Don't remove.
- Flutter is globally set to JDK 21 (`flutter config --jdk-dir`); Gradle won't build on JDK 25.
- This Flutter version has no `RadioGroup`; use `groupValue`/`onChanged` on `RadioListTile`.

## Project rules (`.bob/rules/basic_rules.md`)
- Every public function gets a concise docstring/JSDoc on the *why* and side effects.
- Be concise in wording.
- After each interaction, write a summary to `internal_monologue/` named `YYYY-MM-DD-HH-MM_<summary>.md`.
- Check `SECURITY.md` for security concerns.
