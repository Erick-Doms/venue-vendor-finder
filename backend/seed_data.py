"""
I-load ang data gikan sa assets JSON ngadto sa PostgreSQL.
Run (sulod sa backend, naa ang venv):
    python seed_data.py
Safe i-run balik: i-clear una ang tables, unya i-load pag-usab.
"""
import json
from pathlib import Path

from app.database import Base, SessionLocal, engine
from app.models import Review, Vendor, Venue

ASSETS = Path(__file__).resolve().parent.parent / "assets"


def load(name):
    return json.loads((ASSETS / name).read_text(encoding="utf-8"))


def as_str(v):
    return None if v is None else str(v)


def main():
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        db.query(Review).delete()
        db.query(Vendor).delete()
        db.query(Venue).delete()

        vendors = load("vendors.json")
        for v in vendors:
            db.add(Vendor(
                vendor_id=v["vendor_id"],
                business_name=v["business_name"],
                description=v.get("description"),
                category=v["category"],
                city=v.get("city"),
                province=v.get("province"),
                latitude=float(v["latitude"]),
                longitude=float(v["longitude"]),
                contact_email=v.get("contact_email"),
                contact_number=as_str(v.get("contact_number")),
                is_verified=bool(v.get("is_verified", False)),
            ))

        venues = load("venues.json")
        for v in venues:
            db.add(Venue(
                venue_id=v["venue_id"],
                name=v["name"],
                description=v.get("description"),
                address=v.get("address"),
                contact_number=as_str(v.get("contact_number")),
                city=v.get("city"),
                province=v.get("province"),
                latitude=float(v["latitude"]),
                longitude=float(v["longitude"]),
                capacity=int(v.get("capacity") or 0),
                price_range=v.get("price_range"),
                venue_types=v.get("venue_types") or [],
                image_url=v.get("image_url"),
                is_active=bool(v.get("is_active", True)),
            ))

        reviews = load("reviews.json")
        for r in reviews:
            db.add(Review(
                review_id=str(r["review_id"]),
                entity_type=r["entity_type"],
                entity_id=str(r["entity_id"]),
                review_text=r["review_text"],
                language=r.get("language"),
                rating=r.get("rating"),
                labeled_sentiment=r.get("sentiment"),
                is_synthetic=bool(r.get("is_synthetic", True)),
                predicted_sentiment=r.get("predicted_sentiment"),
                confidence=r.get("confidence"),
            ))

        db.commit()
        print(f"Vendors: {len(vendors)}, Venues: {len(venues)}, Reviews: {len(reviews)}")
    finally:
        db.close()


if __name__ == "__main__":
    main()