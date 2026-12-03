import uuid
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import and_, or_
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Review, User, Vendor, Venue
from app.routers.auth_routes import get_current_user
from app.sentiment import predict


router = APIRouter(
    prefix="/reviews",
    tags=["reviews"],
)


# ==========================================================
# REVIEW INPUT SCHEMA
# ==========================================================

class ReviewCreate(BaseModel):
    entity_type: Literal["vendor", "venue"]

    entity_id: str = Field(
        min_length=3,
        max_length=10,
    )

    review_text: str = Field(
        min_length=3,
        max_length=2000,
    )

    rating: int = Field(
        ge=1,
        le=5,
    )

    language: Literal[
        "Bisaya",
        "Tagalog",
        "English",
        "Mixed",
    ] = "Mixed"


# ==========================================================
# REVIEW OUTPUT SERIALIZER
#
# FIX: Define review_out locally.
# No longer import it from data_routes.py.
# ==========================================================

def review_out(r: Review) -> dict:
    return {
        "review_id": r.review_id,
        "entity_type": r.entity_type,
        "entity_id": r.entity_id,
        "review_text": r.review_text,
        "language": r.language,
        "rating": r.rating,
        "sentiment": r.labeled_sentiment,
        "is_synthetic": r.is_synthetic,
        "predicted_sentiment": r.predicted_sentiment,
        "confidence": r.confidence,
    }


# ==========================================================
# ROLE-BASED ACCESS CONTROL
#
# Customer accounts use the existing database role "user".
# ==========================================================

def require_customer(
    current_user: User = Depends(get_current_user),
) -> User:

    if current_user.role != "user":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail=(
                "Only Customer accounts can submit "
                "ratings and reviews."
            ),
        )

    return current_user


# ==========================================================
# GET ALL REVIEWS FOR ANALYTICS
#
# Include historical reviews from approved listings.
# Exclude pending, rejected and nonexistent listings.
# ==========================================================

@router.get("/all")
def list_all_reviews(
    db: Session = Depends(get_db),
):

    approved_vendor = db.query(
        Vendor.vendor_id
    ).filter(
        Vendor.vendor_id == Review.entity_id,
        Vendor.approval_status == "approved",
    ).exists()

    approved_venue = db.query(
        Venue.venue_id
    ).filter(
        Venue.venue_id == Review.entity_id,
        Venue.approval_status == "approved",
    ).exists()

    rows = (
        db.query(Review)
        .filter(
            or_(
                and_(
                    Review.entity_type == "vendor",
                    approved_vendor,
                ),
                and_(
                    Review.entity_type == "venue",
                    approved_venue,
                ),
            )
        )
        .order_by(Review.review_id)
        .all()
    )

    return [
        review_out(r)
        for r in rows
    ]


# ==========================================================
# CREATE NEW CUSTOMER REVIEW
#
# Customer: Allowed
# Vendor Owner: Restricted
# Venue Owner: Restricted
# Administrator: Restricted
# Guest: Restricted
# ==========================================================

@router.post(
    "",
    status_code=status.HTTP_201_CREATED,
)
def create_review(
    data: ReviewCreate,
    db: Session = Depends(get_db),
    current_user: User = Depends(require_customer),
):

    # ======================================================
    # VALIDATE REVIEW TEXT
    # ======================================================

    clean_text = data.review_text.strip()

    if len(clean_text) < 3:
        raise HTTPException(
            status_code=422,
            detail="Review must contain at least 3 characters.",
        )

    if len(clean_text) > 2000:
        raise HTTPException(
            status_code=422,
            detail="Review cannot exceed 2000 characters.",
        )

    # ======================================================
    # SELECT CORRECT LISTING MODEL
    # ======================================================

    if data.entity_type == "vendor":
        model = Vendor
        id_col = Vendor.vendor_id

    else:
        model = Venue
        id_col = Venue.venue_id

    # ======================================================
    # ONLY APPROVED AND ACTIVE LISTINGS CAN RECEIVE REVIEWS
    # ======================================================

    listing = (
        db.query(model)
        .filter(
            id_col == data.entity_id,
            model.approval_status == "approved",
            model.is_active.isnot(False),
        )
        .with_for_update()
        .first()
    )

    if listing is None:
        raise HTTPException(
            status_code=404,
            detail="Vendor or venue is not available for reviews.",
        )

    # ======================================================
    # MACHINE LEARNING SENTIMENT PREDICTION
    # ======================================================

    result = predict(clean_text)

    # ======================================================
    # CREATE REVIEW RECORD
    # ======================================================

    review = Review(
        review_id=(
            f"RU{uuid.uuid4().hex[:10].upper()}"
        ),

        entity_type=data.entity_type,

        entity_id=data.entity_id,

        review_text=clean_text,

        language=data.language,

        rating=data.rating,

        labeled_sentiment=None,

        is_synthetic=False,

        predicted_sentiment=result["label"],

        confidence=result["confidence"],
    )

    # ======================================================
    # SAVE REVIEW TO POSTGRESQL
    # ======================================================

    try:
        db.add(review)

        db.commit()

    except Exception:
        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to save review to the database.",
        )

    db.refresh(review)

    # ======================================================
    # RETURN ACTUAL REVIEW AND AI PREDICTION
    # ======================================================

    return review_out(review)