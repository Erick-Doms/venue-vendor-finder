import uuid
from typing import Literal

import jwt
from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, Field
from sqlalchemy import and_, or_
from sqlalchemy.orm import Session

from app.auth import ALGORITHM, SECRET_KEY
from app.database import get_db
from app.models import Review, Vendor, Venue
from app.routers.data_routes import review_out
from app.sentiment import predict

router = APIRouter(prefix="/reviews", tags=["reviews"])

bearer_scheme = HTTPBearer(auto_error=False)


class ReviewCreate(BaseModel):
    entity_type: Literal["vendor", "venue"]
    entity_id: str = Field(min_length=3, max_length=10)
    review_text: str = Field(min_length=3, max_length=2000)
    rating: int = Field(ge=1, le=5)
    language: Literal["Bisaya", "Tagalog", "English", "Mixed"] = "Mixed"


def current_user_id(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
) -> int:
    """Kinahanglan login (Bearer token) aron makasulat og review."""
    if credentials is None:
        raise HTTPException(status_code=401, detail="Login required")
    try:
        payload = jwt.decode(credentials.credentials, SECRET_KEY, algorithms=[ALGORITHM])
    except jwt.PyJWTError:
        raise HTTPException(status_code=401, detail="Invalid or expired token")
    return int(payload["sub"])


@router.get("/all")
def list_all_reviews(db: Session = Depends(get_db)):
    """Analytics: existing approved listings, including disabled historical listings."""
    # Keep historical reviews of approved listings, but never expose reviews
    # associated with pending, rejected, or nonexistent listings.
    approved_vendor = db.query(Vendor.vendor_id).filter(
        Vendor.vendor_id == Review.entity_id,
        Vendor.approval_status == "approved",
    ).exists()
    approved_venue = db.query(Venue.venue_id).filter(
        Venue.venue_id == Review.entity_id,
        Venue.approval_status == "approved",
    ).exists()
    rows = db.query(Review).filter(or_(
        and_(Review.entity_type == "vendor", approved_vendor),
        and_(Review.entity_type == "venue", approved_venue),
    )).order_by(Review.review_id).all()
    return [review_out(r) for r in rows]


@router.post("", status_code=status.HTTP_201_CREATED)
def create_review(
    data: ReviewCreate,
    db: Session = Depends(get_db),
    user_id: int = Depends(current_user_id),
):
    model = Vendor if data.entity_type == "vendor" else Venue
    id_col = Vendor.vendor_id if data.entity_type == "vendor" else Venue.venue_id
    listing = db.query(model).filter(
        id_col == data.entity_id,
        model.approval_status == "approved",
        model.is_active.isnot(False),
    ).with_for_update().first()
    if listing is None:
        raise HTTPException(status_code=404, detail="Vendor/venue not available for reviews")

    result = predict(data.review_text)

    review = Review(
        review_id=f"RU{uuid.uuid4().hex[:10].upper()}",
        entity_type=data.entity_type,
        entity_id=data.entity_id,
        review_text=data.review_text.strip(),
        language=data.language,
        rating=data.rating,
        labeled_sentiment=None,
        is_synthetic=False,
        predicted_sentiment=result["label"],
        confidence=result["confidence"],
    )
    db.add(review)
    db.commit()
    db.refresh(review)
    return review_out(review)
