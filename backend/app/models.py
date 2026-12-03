from sqlalchemy import (
    Boolean,
    CheckConstraint,
    Column,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    JSON,
    String,
    Text,
    func,
)

from app.database import Base


# ==========================================================
# ROLE-BASED ACCESS CONTROL (RBAC)
# ==========================================================

ROLE_CUSTOMER = "user"
ROLE_VENDOR_OWNER = "vendor_owner"
ROLE_VENUE_OWNER = "venue_owner"
ROLE_ADMIN = "admin"

ALLOWED_ROLES = frozenset({
    ROLE_CUSTOMER,
    ROLE_VENDOR_OWNER,
    ROLE_VENUE_OWNER,
    ROLE_ADMIN,
})

# Administrator accounts cannot be created
# through ordinary public registration.

PUBLIC_REGISTRATION_ROLES = frozenset({
    ROLE_CUSTOMER,
    ROLE_VENDOR_OWNER,
    ROLE_VENUE_OWNER,
})


# ==========================================================
# USER MODEL
# ==========================================================

class User(Base):
    __tablename__ = "users"

    __table_args__ = (
        CheckConstraint(
            "role IN ('user', 'vendor_owner', "
            "'venue_owner', 'admin')",
            name="ck_users_role",
        ),
    )

    id = Column(
        Integer,
        primary_key=True,
        index=True,
    )

    full_name = Column(
        String(100),
        nullable=False,
    )

    email = Column(
        String(255),
        unique=True,
        index=True,
        nullable=False,
    )

    hashed_password = Column(
        String(255),
        nullable=False,
    )

    # Supported roles:
    # user         = Customer
    # vendor_owner = Vendor Owner
    # venue_owner  = Venue Owner
    # admin        = Administrator

    role = Column(
        String(20),
        default=ROLE_CUSTOMER,
        nullable=False,
    )

    security_questions = Column(
        JSON,
        nullable=True,
    )

    created_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
    )


# ==========================================================
# VENDOR MODEL
# ==========================================================

class Vendor(Base):
    __tablename__ = "vendors"

    vendor_id = Column(
        String(10),
        primary_key=True,
    )

    business_name = Column(
        String(200),
        nullable=False,
    )

    description = Column(
        Text,
        nullable=True,
    )

    category = Column(
        String(50),
        nullable=False,
    )

    city = Column(
        String(100),
        nullable=True,
    )

    province = Column(
        String(100),
        nullable=True,
    )

    latitude = Column(
        Float,
        nullable=False,
    )

    longitude = Column(
        Float,
        nullable=False,
    )

    contact_email = Column(
        String(255),
        nullable=True,
    )

    contact_number = Column(
        String(50),
        nullable=True,
    )

    # Existing field retained for compatibility.
    # Does not represent official accreditation.

    is_verified = Column(
        Boolean,
        default=False,
    )

    is_active = Column(
        Boolean,
        default=True,
    )

    # Existing and seeded listings remain approved.
    # New submissions are explicitly set to pending
    # by the submission API.

    approval_status = Column(
        String(20),
        nullable=False,
        default="approved",
        server_default="approved",
    )

    # ======================================================
    # RBAC: VENDOR LISTING OWNERSHIP
    # ======================================================

    submitted_by_user_id = Column(
        Integer,
        ForeignKey(
            "users.id",
            ondelete="SET NULL",
        ),
        nullable=True,
        index=True,
    )

    # Retained for existing records,
    # admin display and email notifications.

    submitted_by_name = Column(
        String(100),
        nullable=True,
    )

    submitted_by_email = Column(
        String(255),
        nullable=True,
    )

    image_url = Column(
        String(500),
        nullable=True,
    )

    created_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
    )


# ==========================================================
# VENUE MODEL
# ==========================================================

class Venue(Base):
    __tablename__ = "venues"

    venue_id = Column(
        String(10),
        primary_key=True,
    )

    name = Column(
        String(200),
        nullable=False,
    )

    description = Column(
        Text,
        nullable=True,
    )

    address = Column(
        String(300),
        nullable=True,
    )

    contact_number = Column(
        String(50),
        nullable=True,
    )

    city = Column(
        String(100),
        nullable=True,
    )

    province = Column(
        String(100),
        nullable=True,
    )

    latitude = Column(
        Float,
        nullable=False,
    )

    longitude = Column(
        Float,
        nullable=False,
    )

    capacity = Column(
        Integer,
        default=0,
    )

    price_range = Column(
        String(100),
        nullable=True,
    )

    venue_types = Column(
        JSON,
        nullable=True,
    )

    image_url = Column(
        String(500),
        nullable=True,
    )

    is_active = Column(
        Boolean,
        default=True,
    )

    # Existing and seeded listings remain approved.
    # New submissions require administrator approval.

    approval_status = Column(
        String(20),
        nullable=False,
        default="approved",
        server_default="approved",
    )

    # ======================================================
    # RBAC: VENUE LISTING OWNERSHIP
    # ======================================================

    submitted_by_user_id = Column(
        Integer,
        ForeignKey(
            "users.id",
            ondelete="SET NULL",
        ),
        nullable=True,
        index=True,
    )

    # Retained for existing records,
    # admin display and email notifications.

    submitted_by_name = Column(
        String(100),
        nullable=True,
    )

    submitted_by_email = Column(
        String(255),
        nullable=True,
    )

    created_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
    )


# ==========================================================
# REVIEW MODEL
# ==========================================================

class Review(Base):
    __tablename__ = "reviews"

    review_id = Column(
        String(20),
        primary_key=True,
    )

    entity_type = Column(
        String(10),
        nullable=False,
    )

    entity_id = Column(
        String(10),
        nullable=False,
        index=True,
    )

    review_text = Column(
        Text,
        nullable=False,
    )

    language = Column(
        String(20),
        nullable=True,
    )

    rating = Column(
        Integer,
        nullable=True,
    )

    labeled_sentiment = Column(
        String(20),
        nullable=True,
    )

    is_synthetic = Column(
        Boolean,
        default=True,
    )

    predicted_sentiment = Column(
        String(20),
        nullable=True,
    )

    confidence = Column(
        Float,
        nullable=True,
    )

    created_at = Column(
        DateTime(timezone=True),
        server_default=func.now(),
    )