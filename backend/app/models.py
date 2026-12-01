from sqlalchemy import Boolean, Column, DateTime, Float, Integer, JSON, String, Text, func

from app.database import Base


class User(Base):
    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    full_name = Column(String(100), nullable=False)
    email = Column(String(255), unique=True, index=True, nullable=False)
    hashed_password = Column(String(255), nullable=False)
    role = Column(String(20), default="user", nullable=False)
    security_questions = Column(JSON, nullable=True)  # [{"question": "...", "answer_hash": "..."}, ...]
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Vendor(Base):
    __tablename__ = "vendors"

    vendor_id = Column(String(10), primary_key=True)  # VD001, VD002, ...
    business_name = Column(String(200), nullable=False)
    description = Column(Text, nullable=True)
    category = Column(String(50), nullable=False)
    city = Column(String(100), nullable=True)
    province = Column(String(100), nullable=True)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)
    contact_email = Column(String(255), nullable=True)
    contact_number = Column(String(50), nullable=True)
    is_verified = Column(Boolean, default=False)
    is_active = Column(Boolean, default=True)
    # Existing/seed listings stay approved; submission API explicitly sets pending.
    approval_status = Column(String(20), nullable=False, default="approved", server_default="approved")
    submitted_by_name = Column(String(100), nullable=True)
    submitted_by_email = Column(String(255), nullable=True)
    image_url = Column(String(500), nullable=True)  # ✅ Gidugang para sa Vendor photos (VDxxx.png)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Venue(Base):
    __tablename__ = "venues"

    venue_id = Column(String(10), primary_key=True)  # VN001, VN002, ...
    name = Column(String(200), nullable=False)
    description = Column(Text, nullable=True)
    address = Column(String(300), nullable=True)
    contact_number = Column(String(50), nullable=True)
    city = Column(String(100), nullable=True)
    province = Column(String(100), nullable=True)
    latitude = Column(Float, nullable=False)
    longitude = Column(Float, nullable=False)
    capacity = Column(Integer, default=0)
    price_range = Column(String(100), nullable=True)
    venue_types = Column(JSON, nullable=True)  # list, pananglitan ["Wedding", "Debut"]
    image_url = Column(String(500), nullable=True)
    is_active = Column(Boolean, default=True)
    # Existing/seed listings stay approved; submission API explicitly sets pending.
    approval_status = Column(String(20), nullable=False, default="approved", server_default="approved")
    submitted_by_name = Column(String(100), nullable=True)
    submitted_by_email = Column(String(255), nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class Review(Base):
    __tablename__ = "reviews"

    review_id = Column(String(20), primary_key=True)  # RV00001, ...
    entity_type = Column(String(10), nullable=False)  # 'vendor' o 'venue'
    entity_id = Column(String(10), nullable=False, index=True)
    review_text = Column(Text, nullable=False)
    language = Column(String(20), nullable=True)
    rating = Column(Integer, nullable=True)
    labeled_sentiment = Column(String(20), nullable=True)
    is_synthetic = Column(Boolean, default=True)
    predicted_sentiment = Column(String(20), nullable=True)
    confidence = Column(Float, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
