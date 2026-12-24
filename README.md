# dart-bookstore

Online bookstore: browse, buy and track books. Capstone project built with an agentic IDE (IBM Bob).

```
backend/   Python 3.12, FastAPI + SQLAlchemy, PostgreSQL (SQLite for dev/tests), managed with uv
mobile/    Flutter (Android / iOS), managed with pub
```

The two modules only share the REST contract (`backend/app/schemas.py` <-> `mobile/lib/models.dart`,
spec in `backend/openapi.json`, live docs at <http://127.0.0.1:8000/docs>).

## Customer journeys -> screens

| Journey | Where |
|---|---|
| Login / authentication | `login_page.dart` (sign in + create account), `POST /auth/*` |
| Home: order history with *Buy it again*, recommendations from history | Home tab, `GET /orders`, `GET /recommendations` |
| Category, brand, product catalogue, search | Browse tab, `GET /books?category_id&brand_id&q` |
| Product with tentative delivery date + related books | `book_detail_page.dart`, `GET /books/{id}` |
| Basket | Basket tab (+ "You might also like") |
| Delivery address, gift points, payment option | `checkout_page.dart`, `GET/POST /addresses` |
| Payment + confirmation | `payment_page.dart`, `confirmation_page.dart`, `POST /orders` |
| Cancel within 48 h | Orders tab, `POST /orders/{id}/cancel` |

Gift points: 200 on sign-up, 1 point earned per whole currency unit paid, 1 point = $0.10 off.
Cancelling refunds redeemed points and revokes earned ones.

## Data model (PostgreSQL)

```mermaid
erDiagram
    USERS ||--o{ ADDRESSES : has
    USERS ||--o{ ORDERS : places
    ADDRESSES ||--o{ ORDERS : "delivered to"
    ORDERS ||--|{ ORDER_ITEMS : contains
    BOOKS ||--o{ ORDER_ITEMS : "sold as"
    CATEGORIES ||--o{ BOOKS : groups
    BRANDS ||--o{ BOOKS : publishes
```

## Security model (see `SECURITY.md`)

- Username + password; passwords stored as salted PBKDF2-SHA256 (600k iterations), constant-time
  compare, generic 401, 5-try / 5-minute lockout. 2 h HS256 JWT (signature, issuer, expiry verified).
- Every order endpoint is scoped to the caller; other users' orders return 404. Prices and totals are
  recomputed server-side; the client's numbers are never trusted.
- Payment is **simulated**: no card data is collected or stored, only an opaque reference.
- Secrets come from env (`JWT_SECRET`, `DATABASE_URL`); dev secrets live in `backend/.dev/` (gitignored).
- Services bind to `127.0.0.1` only. The token is kept in Android Keystore / iOS Keychain.

**Documented gaps vs `SECURITY.md` (demo only, do not ship):** no MFA, no OIDC/SAML identity provider,
plain HTTP on loopback (debug builds may use cleartext to `10.0.2.2` only; release is HTTPS-only),
no Mend/SAST pipeline, no container image yet. For production: TLS in front, an IdP with MFA,
a shared rate limiter (the lockout is in-memory, per process) and PostgreSQL.

## Run

```bash
# 1. backend (from backend/)
uv sync
scripts/run_dev.sh          # API on http://127.0.0.1:8000 (SQLite in .dev/ by default)
uv run pytest               # tests

# PostgreSQL instead of SQLite:
DATABASE_URL='postgresql+psycopg://USER:PASS@127.0.0.1:5432/bookstore' scripts/run_dev.sh

# 2. mobile (from mobile/)
flutter pub get
flutter emulators --launch Medium_Phone_API_36
flutter run                 # create an account, then shop
flutter analyze && flutter test
# physical device: --dart-define=API_BASE=https://HOST:8000 (needs TLS)
```

Tables are created and the catalogue (5 categories, 5 brands, 14 books) is seeded on first start.

## API

All endpoints except `/auth/*` need `Authorization: Bearer <token>`.

| Method | Path | Purpose |
|---|---|---|
| POST | `/auth/register`, `/auth/login` | `{"username","password"[,"name"]}` -> `{"access_token",...}` |
| GET | `/me` | name + gift-point balance |
| GET | `/categories`, `/brands` | filters |
| GET | `/books`, `/books/{id}` | catalogue (filters + search), detail with related books |
| GET | `/recommendations` | based on order history |
| GET/POST | `/addresses` | delivery addresses |
| GET/POST | `/orders`, GET `/orders/{id}` | history / checkout |
| POST | `/orders/{id}/cancel` | within 48 h of placing |

Regenerate the spec: `cd backend && uv run python scripts/export_openapi.py`.

## Not verified here

PostgreSQL itself (no server available in the dev environment; tests and the dev server use SQLite,
the models use portable SQLAlchemy types). Try it once against a real instance before the demo.
