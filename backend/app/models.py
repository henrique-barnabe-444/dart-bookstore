"""ORM models: the data model derived from the wireframes (see README ER diagram)."""
from datetime import date, datetime, timedelta, timezone

from sqlalchemy import DateTime, ForeignKey, Integer, Numeric, String
from sqlalchemy.orm import Mapped, mapped_column, relationship

from .database import Base

CANCEL_WINDOW = timedelta(hours=48)


def utcnow() -> datetime:
    """Timezone-aware 'now' used for every timestamp column."""
    return datetime.now(timezone.utc)


class User(Base):
    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    username: Mapped[str] = mapped_column(String(64), unique=True, index=True)
    name: Mapped[str] = mapped_column(String(100))
    password: Mapped[str] = mapped_column(String(300))  # "iterations$salt$hash", never clear text
    gift_points: Mapped[int] = mapped_column(Integer, default=0)


class Category(Base):
    __tablename__ = "categories"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(60), unique=True)


class Brand(Base):
    """A publisher/imprint; the 'brands' the shopper can browse."""
    __tablename__ = "brands"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(60), unique=True)


class Book(Base):
    __tablename__ = "books"
    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str] = mapped_column(String(200), index=True)
    author: Mapped[str] = mapped_column(String(100))
    description: Mapped[str] = mapped_column(String(1000), default="")
    price: Mapped[float] = mapped_column(Numeric(8, 2, asdecimal=False))
    delivery_days: Mapped[int] = mapped_column(Integer, default=3)
    category_id: Mapped[int] = mapped_column(ForeignKey("categories.id"), index=True)
    brand_id: Mapped[int] = mapped_column(ForeignKey("brands.id"), index=True)
    category: Mapped[Category] = relationship(lazy="joined")
    brand: Mapped[Brand] = relationship(lazy="joined")

    @property
    def estimated_delivery(self) -> date:
        """Tentative delivery date shown on the product, from today + lead time."""
        return utcnow().date() + timedelta(days=self.delivery_days)


class Address(Base):
    __tablename__ = "addresses"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    label: Mapped[str] = mapped_column(String(40))
    line1: Mapped[str] = mapped_column(String(120))
    city: Mapped[str] = mapped_column(String(60))
    postal_code: Mapped[str] = mapped_column(String(20))
    country: Mapped[str] = mapped_column(String(60))


class Order(Base):
    __tablename__ = "orders"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id"), index=True)
    address_id: Mapped[int] = mapped_column(ForeignKey("addresses.id"))
    status: Mapped[str] = mapped_column(String(12), default="PLACED")  # PLACED | CANCELLED
    payment_method: Mapped[str] = mapped_column(String(20))
    payment_ref: Mapped[str] = mapped_column(String(40))  # opaque; no card data is ever stored
    subtotal: Mapped[float] = mapped_column(Numeric(10, 2, asdecimal=False))
    points_used: Mapped[int] = mapped_column(Integer, default=0)
    discount: Mapped[float] = mapped_column(Numeric(10, 2, asdecimal=False), default=0)
    total: Mapped[float] = mapped_column(Numeric(10, 2, asdecimal=False))
    points_earned: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    address: Mapped[Address] = relationship(lazy="joined")
    items: Mapped[list["OrderItem"]] = relationship(lazy="selectin", cascade="all, delete-orphan")

    @property
    def cancellable_until(self) -> datetime:
        """End of the 48-hour cancellation window."""
        created = self.created_at
        if created.tzinfo is None:  # SQLite drops tzinfo
            created = created.replace(tzinfo=timezone.utc)
        return created + CANCEL_WINDOW

    @property
    def can_cancel(self) -> bool:
        """True while the order is active and inside the cancellation window."""
        return self.status == "PLACED" and utcnow() <= self.cancellable_until


class OrderItem(Base):
    __tablename__ = "order_items"
    id: Mapped[int] = mapped_column(primary_key=True)
    order_id: Mapped[int] = mapped_column(ForeignKey("orders.id"), index=True)
    book_id: Mapped[int] = mapped_column(ForeignKey("books.id"))
    quantity: Mapped[int] = mapped_column(Integer)
    unit_price: Mapped[float] = mapped_column(Numeric(8, 2, asdecimal=False))
    book: Mapped[Book] = relationship(lazy="joined")
