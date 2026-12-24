"""API tests. Env vars must be set before importing `app` (engine is built at import)."""
import os
import uuid

os.environ["DATABASE_URL"] = "sqlite://"
os.environ["JWT_SECRET"] = "t" * 40

from datetime import timedelta  # noqa: E402

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app import auth, models  # noqa: E402
from app.database import SessionLocal  # noqa: E402
from app.main import app  # noqa: E402

ADDRESS = {"label": "Home", "line1": "1 Main St", "city": "Dublin", "postal_code": "D01", "country": "IE"}


@pytest.fixture()
def client():
    with TestClient(app) as c:
        auth._failures.clear()
        yield c


def signup(client, username=None):
    """Register a fresh user (unique name: the in-memory DB lives for the whole run)."""
    username = username or f"u{uuid.uuid4().hex[:10]}"
    r = client.post("/auth/register", json={"username": username, "name": "Alice", "password": "s3cret-pass"})
    assert r.status_code == 201
    return {"Authorization": f"Bearer {r.json()['access_token']}"}


def order_payload(client, h, book_id=1, qty=2, points=0):
    addr = client.post("/addresses", json=ADDRESS, headers=h).json()
    return {
        "items": [{"book_id": book_id, "quantity": qty}],
        "address_id": addr["id"],
        "payment_method": "CARD",
        "points_to_redeem": points,
    }


def test_requires_auth(client):
    assert client.get("/books").status_code == 401
    assert client.get("/books", headers={"Authorization": "Bearer junk"}).status_code == 401


def test_register_login_and_duplicate(client):
    signup(client, "bob")
    assert client.post("/auth/register", json={"username": "BOB", "name": "B", "password": "longenough"}).status_code == 409
    assert client.post("/auth/login", json={"username": "bob", "password": "s3cret-pass"}).status_code == 200
    assert client.post("/auth/login", json={"username": "bob", "password": "wrong"}).status_code == 401
    assert client.post("/auth/login", json={"username": "nobody", "password": "x"}).status_code == 401


def test_lockout_after_failures(client):
    signup(client, "carol")
    for _ in range(auth.MAX_FAILURES):
        client.post("/auth/login", json={"username": "carol", "password": "bad"})
    assert client.post("/auth/login", json={"username": "carol", "password": "s3cret-pass"}).status_code == 401


def test_register_validation(client):
    assert client.post("/auth/register", json={"username": "x", "name": "n", "password": "short"}).status_code == 422


def test_catalogue_filters_and_detail(client):
    h = signup(client)
    cats = client.get("/categories", headers=h).json()
    assert len(cats) == 5
    fiction = next(c for c in cats if c["name"] == "Fiction")
    books = client.get("/books", params={"category_id": fiction["id"]}, headers=h).json()
    assert books and all(b["category"]["name"] == "Fiction" for b in books)
    assert client.get("/books", params={"q": "python"}, headers=h).json()[0]["title"] == "Fluent Python"
    detail = client.get(f"/books/{books[0]['id']}", headers=h).json()
    assert detail["estimated_delivery"] and detail["related"]
    assert client.get("/books/9999", headers=h).status_code == 404


def test_order_points_and_cancel(client):
    h = signup(client)
    me = client.get("/me", headers=h).json()
    start = me["gift_points"]
    book = client.get("/books/1", headers=h).json()
    r = client.post("/orders", json=order_payload(client, h, 1, 2, points=50), headers=h)
    assert r.status_code == 201
    o = r.json()
    assert o["subtotal"] == round(book["price"] * 2, 2)
    assert o["discount"] == 5.0 and o["total"] == round(o["subtotal"] - 5.0, 2)
    assert o["can_cancel"] and o["payment_ref"].startswith("PAY-")
    assert client.get("/me", headers=h).json()["gift_points"] == start - 50 + o["points_earned"]

    c = client.post(f"/orders/{o['id']}/cancel", headers=h)
    assert c.status_code == 200 and c.json()["status"] == "CANCELLED"
    assert client.get("/me", headers=h).json()["gift_points"] == start
    assert client.post(f"/orders/{o['id']}/cancel", headers=h).status_code == 409


def test_cancel_after_window_rejected(client):
    h = signup(client)
    o = client.post("/orders", json=order_payload(client, h), headers=h).json()
    with SessionLocal() as db:
        order = db.get(models.Order, o["id"])
        order.created_at = order.created_at - timedelta(hours=49)
        db.commit()
    assert client.post(f"/orders/{o['id']}/cancel", headers=h).status_code == 409


def test_order_validation_and_isolation(client):
    h = signup(client)
    p = order_payload(client, h)
    assert client.post("/orders", json={**p, "points_to_redeem": 10_000}, headers=h).status_code == 422
    assert client.post("/orders", json={**p, "items": [{"book_id": 999, "quantity": 1}]}, headers=h).status_code == 422
    assert client.post("/orders", json={**p, "address_id": 999}, headers=h).status_code == 422
    o = client.post("/orders", json=p, headers=h).json()
    other = signup(client)
    assert client.get(f"/orders/{o['id']}", headers=other).status_code == 404
    assert client.post(f"/orders/{o['id']}/cancel", headers=other).status_code == 404
    assert client.post("/orders", json=p, headers=other).status_code == 422  # not their address


def test_history_and_recommendations(client):
    h = signup(client)
    assert len(client.get("/recommendations", headers=h).json()) == 6  # fallback
    client.post("/orders", json=order_payload(client, h, 7, 1), headers=h)  # a Technology book
    recs = client.get("/recommendations", headers=h).json()
    assert recs and all(b["category"]["name"] == "Technology" and b["id"] != 7 for b in recs)
    assert len(client.get("/orders", headers=h).json()) == 1
