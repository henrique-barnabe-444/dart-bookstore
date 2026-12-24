"""FastAPI app: catalogue, recommendations, addresses, checkout and order history."""
import logging
import math
import secrets
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, HTTPException
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from . import models, schemas
from .auth import current_user, router as auth_router
from .database import Base, SessionLocal, engine, get_db
from .seed import seed

logger = logging.getLogger("bookstore.api")


@asynccontextmanager
async def lifespan(_: FastAPI):
    """Create tables and seed the catalogue at startup (side effect: writes to the DB)."""
    Base.metadata.create_all(engine)
    with SessionLocal() as db:
        seed(db)
    yield


app = FastAPI(title="Bookstore API", version="0.1.0", lifespan=lifespan)
app.include_router(auth_router)
AuthUser = Depends(current_user)


@app.get("/me", response_model=schemas.UserOut)
def me(user: models.User = AuthUser):
    """Profile + gift-point balance for the signed-in shopper."""
    return user


@app.get("/categories", response_model=list[schemas.NamedOut], dependencies=[AuthUser])
def categories(db: Session = Depends(get_db)):
    """All book categories."""
    return db.scalars(select(models.Category).order_by(models.Category.name)).all()


@app.get("/brands", response_model=list[schemas.NamedOut], dependencies=[AuthUser])
def brands(db: Session = Depends(get_db)):
    """All brands (publishers)."""
    return db.scalars(select(models.Brand).order_by(models.Brand.name)).all()


@app.get("/books", response_model=list[schemas.BookOut], dependencies=[AuthUser])
def books(
    category_id: int | None = None,
    brand_id: int | None = None,
    q: str | None = None,
    db: Session = Depends(get_db),
):
    """Catalogue, optionally filtered by category, brand and a title/author search.

    The search text is bound as a parameter (no SQL built from user input).
    """
    stmt = select(models.Book).order_by(models.Book.title)
    if category_id is not None:
        stmt = stmt.where(models.Book.category_id == category_id)
    if brand_id is not None:
        stmt = stmt.where(models.Book.brand_id == brand_id)
    if q:
        like = f"%{q.strip()[:60].lower()}%"
        stmt = stmt.where(
            func.lower(models.Book.title).like(like) | func.lower(models.Book.author).like(like)
        )
    return db.scalars(stmt).all()


@app.get("/books/{book_id}", response_model=schemas.BookDetailOut, dependencies=[AuthUser])
def book_detail(book_id: int, db: Session = Depends(get_db)):
    """One book with its tentative delivery date and related books (same category or brand)."""
    book = db.get(models.Book, book_id)
    if book is None:
        raise HTTPException(404, "Book not found")
    related = db.scalars(
        select(models.Book)
        .where(
            models.Book.id != book.id,
            (models.Book.category_id == book.category_id) | (models.Book.brand_id == book.brand_id),
        )
        .order_by(models.Book.title)
        .limit(6)
    ).all()
    return {**schemas.BookOut.model_validate(book).model_dump(), "related": related}


@app.get("/recommendations", response_model=list[schemas.BookOut])
def recommendations(db: Session = Depends(get_db), user: models.User = AuthUser):
    """Books from the categories the user bought most, excluding books already bought.

    Falls back to the catalogue's first books for users with no (active) order history.
    """
    bought = db.execute(
        select(models.Book.id, models.Book.category_id)
        .join(models.OrderItem, models.OrderItem.book_id == models.Book.id)
        .join(models.Order, models.Order.id == models.OrderItem.order_id)
        .where(models.Order.user_id == user.id, models.Order.status == "PLACED")
    ).all()
    stmt = select(models.Book).order_by(models.Book.title).limit(6)
    if bought:
        counts: dict[int, int] = {}
        for _, cat in bought:
            counts[cat] = counts.get(cat, 0) + 1
        top = sorted(counts, key=counts.get, reverse=True)[:2]
        stmt = (
            select(models.Book)
            .where(models.Book.category_id.in_(top), models.Book.id.not_in({b for b, _ in bought}))
            .order_by(models.Book.title)
            .limit(6)
        )
    return db.scalars(stmt).all()


@app.get("/addresses", response_model=list[schemas.AddressOut])
def list_addresses(db: Session = Depends(get_db), user: models.User = AuthUser):
    """The caller's saved delivery addresses."""
    return db.scalars(select(models.Address).where(models.Address.user_id == user.id)).all()


@app.post("/addresses", response_model=schemas.AddressOut, status_code=201)
def add_address(body: schemas.AddressIn, db: Session = Depends(get_db), user: models.User = AuthUser):
    """Save a delivery address for the caller. Side effect: inserts a row."""
    address = models.Address(user_id=user.id, **body.model_dump())
    db.add(address)
    db.commit()
    return address


@app.get("/orders", response_model=list[schemas.OrderOut])
def list_orders(db: Session = Depends(get_db), user: models.User = AuthUser):
    """Order history, newest first (drives the 'Buy it again' feature)."""
    return db.scalars(
        select(models.Order)
        .where(models.Order.user_id == user.id)
        .order_by(models.Order.created_at.desc(), models.Order.id.desc())
    ).all()


def _own_order(db: Session, order_id: int, user: models.User) -> models.Order:
    """Fetch an order the caller owns; 404 for others' orders (no existence leak)."""
    order = db.get(models.Order, order_id)
    if order is None or order.user_id != user.id:
        raise HTTPException(404, "Order not found")
    return order


@app.get("/orders/{order_id}", response_model=schemas.OrderOut)
def get_order(order_id: int, db: Session = Depends(get_db), user: models.User = AuthUser):
    """One of the caller's orders."""
    return _own_order(db, order_id, user)


@app.post("/orders", response_model=schemas.OrderOut, status_code=201)
def place_order(body: schemas.OrderIn, db: Session = Depends(get_db), user: models.User = AuthUser):
    """Validate the basket server-side, apply gift points, 'charge' and store the order.

    Prices come from the DB, never from the client. Payment is simulated: only an
    opaque reference is kept, never card data. Side effects: debits redeemed points,
    credits earned points, writes the order. Redeemable points are capped by balance
    and by the subtotal.
    """
    address = db.get(models.Address, body.address_id)
    if address is None or address.user_id != user.id:
        raise HTTPException(422, "Unknown address")
    quantities: dict[int, int] = {}
    for line in body.items:
        quantities[line.book_id] = quantities.get(line.book_id, 0) + line.quantity
    found = {b.id: b for b in db.scalars(select(models.Book).where(models.Book.id.in_(quantities)))}
    if len(found) != len(quantities) or any(q > 20 for q in quantities.values()):
        raise HTTPException(422, "Invalid items")

    subtotal = round(sum(found[i].price * q for i, q in quantities.items()), 2)
    max_points = math.floor(subtotal / schemas.POINT_VALUE)
    if body.points_to_redeem > min(user.gift_points, max_points):
        raise HTTPException(422, "Invalid gift points")
    discount = round(body.points_to_redeem * schemas.POINT_VALUE, 2)
    total = round(subtotal - discount, 2)
    earned = math.floor(total) * schemas.EARN_PER_CURRENCY_UNIT

    order = models.Order(
        user_id=user.id, address_id=address.id, payment_method=body.payment_method,
        payment_ref=f"PAY-{secrets.token_hex(8).upper()}", subtotal=subtotal,
        points_used=body.points_to_redeem, discount=discount, total=total, points_earned=earned,
        items=[
            models.OrderItem(book_id=i, quantity=q, unit_price=found[i].price)
            for i, q in quantities.items()
        ],
    )
    user.gift_points += earned - body.points_to_redeem
    db.add(order)
    db.commit()
    logger.info("order placed", extra={"order_id": order.id, "user_id": user.id})
    return order


@app.post("/orders/{order_id}/cancel", response_model=schemas.OrderOut)
def cancel_order(order_id: int, db: Session = Depends(get_db), user: models.User = AuthUser):
    """Cancel within 48 h of placing; 409 afterwards or if already cancelled.

    Side effect: refunds redeemed points and revokes earned points (never below 0).
    """
    order = _own_order(db, order_id, user)
    if not order.can_cancel:
        raise HTTPException(409, "Order can no longer be cancelled")
    order.status = "CANCELLED"
    user.gift_points = max(0, user.gift_points + order.points_used - order.points_earned)
    db.commit()
    logger.info("order cancelled", extra={"order_id": order.id, "user_id": user.id})
    return order
