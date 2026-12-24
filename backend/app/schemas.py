"""REST contract. Mirrored by `mobile/lib/models.dart`; change both together."""
from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

PaymentMethod = Literal["CARD", "PAYPAL", "CASH_ON_DELIVERY"]
POINT_VALUE = 0.10  # currency value of one gift point
EARN_PER_CURRENCY_UNIT = 1  # points earned per whole currency unit paid


class LoginIn(BaseModel):
    username: str = Field(min_length=1, max_length=64)
    password: str = Field(min_length=1, max_length=128)


class RegisterIn(BaseModel):
    username: str = Field(min_length=3, max_length=32, pattern=r"^[A-Za-z0-9_.-]+$")
    name: str = Field(min_length=1, max_length=100)
    password: str = Field(min_length=8, max_length=128)

    @field_validator("username")
    @classmethod
    def _lower(cls, v: str) -> str:
        return v.lower()


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "Bearer"
    expires_in: int


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    username: str
    name: str
    gift_points: int


class NamedOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    name: str


class BookOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    title: str
    author: str
    description: str
    price: float
    category: NamedOut
    brand: NamedOut
    estimated_delivery: date


class BookDetailOut(BookOut):
    related: list[BookOut]


class AddressIn(BaseModel):
    label: str = Field(min_length=1, max_length=40)
    line1: str = Field(min_length=1, max_length=120)
    city: str = Field(min_length=1, max_length=60)
    postal_code: str = Field(min_length=1, max_length=20)
    country: str = Field(min_length=1, max_length=60)


class AddressOut(AddressIn):
    model_config = ConfigDict(from_attributes=True)
    id: int


class OrderLineIn(BaseModel):
    book_id: int
    quantity: int = Field(ge=1, le=20)


class OrderIn(BaseModel):
    items: list[OrderLineIn] = Field(min_length=1, max_length=50)
    address_id: int
    payment_method: PaymentMethod
    points_to_redeem: int = Field(default=0, ge=0)


class OrderItemOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    book: BookOut
    quantity: int
    unit_price: float


class OrderOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: int
    status: str
    payment_method: str
    payment_ref: str
    subtotal: float
    points_used: int
    discount: float
    total: float
    points_earned: int
    created_at: datetime
    cancellable_until: datetime
    can_cancel: bool
    address: AddressOut
    items: list[OrderItemOut]
