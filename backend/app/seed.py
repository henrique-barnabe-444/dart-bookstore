"""Demo catalogue seeded on first start (no users are created: shoppers register)."""
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from . import models

CATEGORIES = ["Fiction", "Science", "Technology", "History", "Children"]
BRANDS = ["Penguin", "O'Reilly", "HarperCollins", "Oxford Press", "Scholastic"]

# (title, author, price, category, brand, delivery_days)
BOOKS = [
    ("The Quiet Harbor", "Mara Ellis", 14.99, "Fiction", "Penguin", 2),
    ("Midnight in Lisbon", "Tomas Reyes", 12.50, "Fiction", "HarperCollins", 3),
    ("Paper Lanterns", "Yuki Tanaka", 16.00, "Fiction", "Penguin", 4),
    ("Cosmos Unbound", "Ada Whitfield", 24.90, "Science", "Oxford Press", 3),
    ("The Living Cell", "Dr. Priya Nair", 29.00, "Science", "Oxford Press", 5),
    ("Deep Ocean Atlas", "Lars Holm", 21.75, "Science", "HarperCollins", 4),
    ("Fluent Python", "Luciano Ramalho", 59.99, "Technology", "O'Reilly", 3),
    ("Designing Data Systems", "Martin Kerr", 54.50, "Technology", "O'Reilly", 6),
    ("Flutter in Action", "Eric Windmill", 39.99, "Technology", "O'Reilly", 2),
    ("Empires of Salt", "Hannah Brooks", 19.99, "History", "Oxford Press", 5),
    ("The Silk Roads Revisited", "Peter Frankel", 22.40, "History", "HarperCollins", 4),
    ("Little Fox Learns to Fly", "Nora Blake", 8.99, "Children", "Scholastic", 2),
    ("The Giant Bedtime Book", "Sam Rivers", 11.25, "Children", "Scholastic", 3),
    ("Dino Detectives", "Ivy Moon", 9.75, "Children", "Scholastic", 2),
]

DESCRIPTION = "A reader favourite from our catalogue."


def seed(db: Session) -> None:
    """Insert categories, brands and books if the catalogue is empty (idempotent)."""
    if db.scalar(select(func.count()).select_from(models.Book)):
        return
    cats = {n: models.Category(name=n) for n in CATEGORIES}
    brands = {n: models.Brand(name=n) for n in BRANDS}
    db.add_all([*cats.values(), *brands.values()])
    db.flush()
    db.add_all(
        models.Book(
            title=t, author=a, description=DESCRIPTION, price=p,
            category_id=cats[c].id, brand_id=brands[b].id, delivery_days=d,
        )
        for t, a, p, c, b, d in BOOKS
    )
    db.commit()
