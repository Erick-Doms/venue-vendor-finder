import os
import logging
import smtplib
import ssl
import random
import re
import uuid

from email.message import EmailMessage
from pathlib import Path
from ipaddress import ip_address, ip_network
from urllib.parse import urlsplit, urlunsplit

from fastapi import (
    APIRouter,
    BackgroundTasks,
    Depends,
    File,
    HTTPException,
    Query,
    UploadFile,
    status,
)

from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Review, User, Vendor, Venue

from app.routers.auth_routes import (
    get_current_user,
    require_admin,
)


router = APIRouter(tags=["data"])

logger = logging.getLogger(__name__)

BASE_DIR = Path(__file__).resolve().parent.parent.parent
STATIC_DIR = BASE_DIR / "static"

ALLOWED_IMAGE_EXTS = {
    ".jpg",
    ".jpeg",
    ".png",
    ".webp",
}

ROLE_CUSTOMER = "user"
ROLE_VENDOR_OWNER = "vendor_owner"
ROLE_VENUE_OWNER = "venue_owner"
ROLE_ADMIN = "admin"


# ==========================================================
# ROLE-BASED ACCESS CONTROL
# ==========================================================

def require_vendor_owner(
    current_user: User = Depends(get_current_user),
) -> User:

    if current_user.role != ROLE_VENDOR_OWNER:
        raise HTTPException(
            status_code=403,
            detail="Vendor Owner access required",
        )

    return current_user


def require_venue_owner(
    current_user: User = Depends(get_current_user),
) -> User:

    if current_user.role != ROLE_VENUE_OWNER:
        raise HTTPException(
            status_code=403,
            detail="Venue Owner access required",
        )

    return current_user


def require_business_owner(
    current_user: User = Depends(get_current_user),
) -> User:

    if current_user.role not in (
        ROLE_VENDOR_OWNER,
        ROLE_VENUE_OWNER,
    ):
        raise HTTPException(
            status_code=403,
            detail="Business owner access required",
        )

    return current_user


# ==========================================================
# DYNAMIC IMAGE PATHS
# ==========================================================

_LOCAL_IMAGE_NETWORKS = tuple(
    ip_network(network)
    for network in (
        "127.0.0.0/8",
        "10.0.0.0/8",
        "172.16.0.0/12",
        "192.168.0.0/16",
    )
)

_IMAGE_PREFIXES = (
    "/static/vendors/",
    "/static/venues/",
)


def normalize_image_path(
    raw_url: str | None,
) -> str | None:

    value = (raw_url or "").strip()

    if not value:
        return None

    if value.startswith(
        ("static/vendors/", "static/venues/")
    ):
        return "/" + value

    if value.startswith(_IMAGE_PREFIXES):
        return value

    try:
        parts = urlsplit(value)
        host = (parts.hostname or "").lower()

        if (
            parts.scheme not in ("http", "https")
            or not parts.path.startswith(_IMAGE_PREFIXES)
        ):
            return value

        local = host in (
            "localhost",
            "::1",
            "0.0.0.0",
        )

        if not local:
            try:
                address = ip_address(host)

                local = any(
                    address in network
                    for network in _LOCAL_IMAGE_NETWORKS
                )

            except ValueError:
                local = False

        if local:
            return urlunsplit(
                (
                    "",
                    "",
                    parts.path,
                    parts.query,
                    parts.fragment,
                )
            )

    except ValueError:
        pass

    return value


# ==========================================================
# GMAIL APPROVAL / REJECTION NOTIFICATIONS
# ==========================================================

def send_submission_email(
    to_email: str | None,
    submitter_name: str | None,
    entity_type: str,
    entity_id: str,
    listing_name: str,
    decision: str,
) -> None:

    if not to_email or not to_email.strip():
        logger.warning(
            "No submitter email for %s; notification skipped",
            entity_id,
        )
        return

    try:
        smtp_server = os.getenv(
            "SMTP_SERVER",
            "smtp.gmail.com",
        )

        smtp_port = int(
            os.getenv("SMTP_PORT", "587")
        )

        smtp_user = os.getenv(
            "SMTP_USER",
            "",
        ).strip()

        smtp_password = os.getenv(
            "SMTP_PASSWORD",
            "",
        ).strip()

        if not smtp_user or not smtp_password:
            logger.warning(
                "SMTP not configured; notification skipped for %s",
                entity_id,
            )
            return

        name = submitter_name or "User"

        kind = (
            "business"
            if entity_type == "vendor"
            else "venue"
        )

        if decision == "approved":

            subject = (
                "Venue Vendor Finder - Submission Approved"
            )

            text = (
                f"Hello {name},\n\n"
                f"Congratulations! Your {kind} submission, "
                f"{listing_name} ({entity_id}), "
                "has been approved by our administrator.\n\n"
                "Your listing is now published in the "
                "Caraga directory and map.\n\n"
                "Thank you for using Venue Vendor Finder!"
            )

        else:

            subject = (
                "Venue Vendor Finder - Submission Rejected"
            )

            text = (
                f"Hello {name},\n\n"
                f"Your {kind} submission, "
                f"{listing_name} ({entity_id}), "
                "has been reviewed but was not approved "
                "by our administrator.\n\n"
                "Your listing will not appear in the "
                "public directory or map.\n\n"
                "Please review your business or venue "
                "information before submitting again.\n\n"
                "Thank you for your understanding."
            )

        msg = EmailMessage()

        msg["Subject"] = subject

        msg["From"] = (
            f"Venue Vendor Finder <{smtp_user}>"
        )

        msg["To"] = to_email.strip()

        msg.set_content(
            text
            + "\n\nAutomated System Email | Caraga Region XIII"
        )

        with smtplib.SMTP(
            smtp_server,
            smtp_port,
            timeout=15,
        ) as server:

            server.starttls(
                context=ssl.create_default_context()
            )

            server.login(
                smtp_user,
                smtp_password,
            )

            server.send_message(msg)

        logger.info(
            "Submission email sent for %s (%s)",
            entity_id,
            decision,
        )

    except Exception as exc:

        logger.error(
            "Submission email failed for %s (%s): %s",
            entity_id,
            decision,
            type(exc).__name__,
        )


# ==========================================================
# CARAGA LOCATION COORDINATES
# ==========================================================

CARAGA_CITY_COORDS = {
    "butuan city": (8.9475, 125.5406),
    "cabadbaran city": (9.1228, 125.5356),
    "bayugan city": (8.7144, 125.7481),
    "surigao city": (9.7890, 125.4950),
    "tandag city": (9.0786, 126.1986),
    "bislig city": (8.2111, 126.3222),
    "san francisco": (8.5061, 125.9781),
    "prosperidad": (8.5994, 125.9156),
    "trento": (8.0469, 126.0653),
    "mangagoy": (8.1872, 126.3533),
    "siargao": (9.8482, 126.0458),
    "general luna": (9.7894, 126.1567),
    "dapa": (9.7586, 126.0531),
}


# ==========================================================
# VENDOR INPUT SCHEMA
# ==========================================================

class VendorCreateIn(BaseModel):

    business_name: str = Field(
        ...,
        min_length=2,
        max_length=200,
    )

    category: str = Field(
        ...,
        min_length=2,
        max_length=50,
    )

    specialization: str | None = Field(
        default=None,
        max_length=120,
    )

    description: str | None = None

    city: str = Field(
        ...,
        min_length=2,
        max_length=100,
    )

    province: str = Field(
        ...,
        min_length=2,
        max_length=100,
    )

    latitude: float | None = None

    longitude: float | None = None

    contact_email: str | None = Field(
        default=None,
        max_length=255,
    )

    contact_number: str | None = Field(
        default=None,
        max_length=50,
    )

    image_url: str | None = Field(
        default=None,
        max_length=500,
    )


# ==========================================================
# VENUE INPUT SCHEMA
# ==========================================================

class VenueCreateIn(BaseModel):

    name: str = Field(
        ...,
        min_length=2,
        max_length=200,
    )

    description: str | None = None

    address: str | None = Field(
        default=None,
        max_length=255,
    )

    contact_number: str | None = Field(
        default=None,
        max_length=50,
    )

    city: str = Field(
        ...,
        min_length=2,
        max_length=100,
    )

    province: str = Field(
        ...,
        min_length=2,
        max_length=100,
    )

    latitude: float | None = None

    longitude: float | None = None

    capacity: int | None = Field(
        default=None,
        ge=1,
    )

    price_range: str | None = Field(
        default=None,
        max_length=100,
    )

    venue_types: list[str] = Field(
        default_factory=list,
    )

    image_url: str | None = Field(
        default=None,
        max_length=500,
    )


# ==========================================================
# ADMIN APPROVAL SCHEMA
# ==========================================================

class ApprovalDecision(BaseModel):
    decision: str


# ==========================================================
# AUTOMATIC VENDOR ID
# ==========================================================

def _next_vendor_id(db: Session) -> str:

    existing_ids = db.query(
        Vendor.vendor_id
    ).all()

    max_num = 0

    for (vid,) in existing_ids:

        match = re.search(
            r"(\d+)$",
            vid or "",
        )

        if match:
            max_num = max(
                max_num,
                int(match.group(1)),
            )

    return f"VD{max_num + 1:03d}"


# ==========================================================
# AUTOMATIC VENUE ID
# ==========================================================

def _next_venue_id(db: Session) -> str:

    existing_ids = db.query(
        Venue.venue_id
    ).all()

    max_num = 0

    for (vid,) in existing_ids:

        match = re.search(
            r"(\d+)$",
            vid or "",
        )

        if match:
            max_num = max(
                max_num,
                int(match.group(1)),
            )

    return f"VN{max_num + 1:03d}"


# ==========================================================
# VENDOR OUTPUT
# ==========================================================

def vendor_out(v: Vendor) -> dict:

    static_img = (
        normalize_image_path(v.image_url)
        or f"/static/vendors/{v.vendor_id}.png"
    )

    return {
        "vendor_id": v.vendor_id,
        "business_name": v.business_name,
        "description": v.description,
        "category": v.category,
        "city": v.city,
        "province": v.province,
        "latitude": v.latitude,
        "longitude": v.longitude,
        "contact_email": v.contact_email,
        "contact_number": v.contact_number,
        "is_verified": v.is_verified,
        "image_url": static_img,

        "is_active": (
            v.approval_status == "approved"
            and v.is_active is not False
        ),

        "approval_status": v.approval_status,
        "submitted_by_user_id": v.submitted_by_user_id,
        "submitted_by_name": v.submitted_by_name,
        "submitted_by_email": v.submitted_by_email,

        "created_at": (
            v.created_at.isoformat()
            if v.created_at
            else None
        ),
    }


# ==========================================================
# VENUE OUTPUT
# ==========================================================

def venue_out(v: Venue) -> dict:

    static_img = (
        normalize_image_path(v.image_url)
        or f"/static/venues/{v.venue_id}.png"
    )

    return {
        "venue_id": v.venue_id,
        "name": v.name,
        "description": v.description,
        "address": v.address,
        "contact_number": v.contact_number,
        "city": v.city,
        "province": v.province,
        "latitude": v.latitude,
        "longitude": v.longitude,
        "capacity": v.capacity,
        "price_range": v.price_range,
        "venue_types": v.venue_types or [],
        "image_url": static_img,

        "is_active": (
            v.approval_status == "approved"
            and v.is_active is not False
        ),

        "approval_status": v.approval_status,
        "submitted_by_user_id": v.submitted_by_user_id,
        "submitted_by_name": v.submitted_by_name,
        "submitted_by_email": v.submitted_by_email,

        "created_at": (
            v.created_at.isoformat()
            if v.created_at
            else None
        ),
    }


# ==========================================================
# PUBLIC DIRECTORY SERIALIZERS
# Do not expose private submitter account information.
# ==========================================================

def public_vendor_out(v: Vendor) -> dict:

    result = vendor_out(v)

    result.pop("submitted_by_user_id", None)
    result.pop("submitted_by_name", None)
    result.pop("submitted_by_email", None)

    return result


def public_venue_out(v: Venue) -> dict:

    result = venue_out(v)

    result.pop("submitted_by_user_id", None)
    result.pop("submitted_by_name", None)
    result.pop("submitted_by_email", None)

    return result


# ==========================================================
# REVIEW OUTPUT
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
# ROUTE 1: IMAGE UPLOAD
# ==========================================================

@router.post("/upload-image")
async def upload_image(
    entity_type: str = Query(
        "venue",
        description="'vendor' or 'venue'",
    ),

    file: UploadFile = File(...),

    current_user: User = Depends(
        require_business_owner
    ),
):

    if entity_type not in ("vendor", "venue"):
        raise HTTPException(
            status_code=400,
            detail="entity_type must be 'vendor' or 'venue'",
        )

    expected_role = (
        ROLE_VENDOR_OWNER
        if entity_type == "vendor"
        else ROLE_VENUE_OWNER
    )

    if current_user.role != expected_role:
        raise HTTPException(
            status_code=403,
            detail=f"{entity_type.capitalize()} owner access required",
        )

    ext = os.path.splitext(
        file.filename or ""
    )[1].lower()

    if ext not in ALLOWED_IMAGE_EXTS:

        content_type = (
            file.content_type or ""
        ).lower()

        if "jpeg" in content_type or "jpg" in content_type:
            ext = ".jpg"

        elif "webp" in content_type:
            ext = ".webp"

        elif "png" in content_type:
            ext = ".png"

        else:
            raise HTTPException(
                status_code=400,
                detail=(
                    "Unsupported image format. "
                    "Please use PNG, JPG, or WEBP."
                ),
            )

    folder = (
        "vendors"
        if entity_type == "vendor"
        else "venues"
    )

    target_dir = STATIC_DIR / folder

    target_dir.mkdir(
        parents=True,
        exist_ok=True,
    )

    filename = (
        f"upload_{uuid.uuid4().hex[:12]}{ext}"
    )

    dest = target_dir / filename

    contents = await file.read()

    if not contents:
        raise HTTPException(
            status_code=400,
            detail="Uploaded file is empty",
        )

    with open(dest, "wb") as f:
        f.write(contents)

    return {
        "image_url": f"/static/{folder}/{filename}"
    }


# ==========================================================
# ROUTE 2: PUBLIC VENDOR LIST
# ==========================================================

@router.get("/vendors")
def list_vendors(
    category: str | None = None,

    q: str | None = Query(
        default=None,
        description="Search for a business name",
    ),

    db: Session = Depends(get_db),
):

    query = db.query(Vendor).filter(
        Vendor.approval_status == "approved",
        Vendor.is_active.isnot(False),
    )

    if category:
        query = query.filter(
            Vendor.category == category
        )

    if q:
        query = query.filter(
            Vendor.business_name.ilike(f"%{q}%")
        )

    return [
        public_vendor_out(v)
        for v in query.order_by(
            Vendor.business_name
        ).all()
    ]


# ==========================================================
# ROUTE 3: CREATE VENDOR
# VENDOR OWNER ONLY
# ==========================================================

@router.post(
    "/vendors",
    status_code=status.HTTP_201_CREATED,
)
def create_vendor(
    data: VendorCreateIn,

    db: Session = Depends(get_db),

    current_user: User = Depends(
        require_vendor_owner
    ),
):

    city_clean = data.city.strip()

    province_clean = data.province.strip()

    cat_clean = (
        data.category.strip()
        .upper()
        .replace(" ", "_")
    )

    base_lat, base_lng = CARAGA_CITY_COORDS.get(
        city_clean.lower(),
        (8.9475, 125.5406),
    )

    lat = (
        data.latitude
        if data.latitude is not None
        else base_lat + random.uniform(
            -0.004,
            0.004,
        )
    )

    lng = (
        data.longitude
        if data.longitude is not None
        else base_lng + random.uniform(
            -0.004,
            0.004,
        )
    )

    desc_parts = []

    if data.specialization and data.specialization.strip():

        desc_parts.append(
            f"Specialization: {data.specialization.strip()}"
        )

    if data.description and data.description.strip():

        desc_parts.append(
            data.description.strip()
        )

    full_description = (
        " — ".join(desc_parts)
        if desc_parts
        else None
    )

    v_id = _next_vendor_id(db)

    final_img = (
        normalize_image_path(data.image_url)
        or f"/static/vendors/{v_id}.png"
    )

    vendor = Vendor(
        vendor_id=v_id,

        business_name=data.business_name.strip(),

        description=full_description,

        category=cat_clean,

        city=city_clean,

        province=province_clean,

        latitude=lat,

        longitude=lng,

        contact_email=(
            data.contact_email.strip()
            if data.contact_email
            and data.contact_email.strip()
            else None
        ),

        contact_number=(
            data.contact_number.strip()
            if data.contact_number
            and data.contact_number.strip()
            else None
        ),

        image_url=final_img,

        # ADMIN APPROVAL

        is_verified=False,

        is_active=False,

        approval_status="pending",

        # ACCOUNT OWNERSHIP

        submitted_by_user_id=current_user.id,

        submitted_by_name=current_user.full_name,

        submitted_by_email=current_user.email,
    )

    try:

        db.add(vendor)

        db.commit()

        db.refresh(vendor)

    except Exception:

        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to save vendor submission",
        )

    return vendor_out(vendor)


# ==========================================================
# ROUTE 4: GET VENDOR DETAILS
# ==========================================================

@router.get("/vendors/{vendor_id}")
def get_vendor(
    vendor_id: str,

    db: Session = Depends(get_db),
):

    v = db.query(Vendor).filter(
        Vendor.vendor_id == vendor_id,
        Vendor.approval_status == "approved",
        Vendor.is_active.isnot(False),
    ).first()

    if not v:
        raise HTTPException(
            status_code=404,
            detail="Vendor not found",
        )

    return public_vendor_out(v)


# ==========================================================
# ROUTE 5: PUBLIC VENUE LIST
# ==========================================================

@router.get("/venues")
def list_venues(
    q: str | None = Query(
        default=None,
        description="Search for a venue name",
    ),

    db: Session = Depends(get_db),
):

    query = db.query(Venue).filter(
        Venue.approval_status == "approved",
        Venue.is_active.isnot(False),
    )

    if q:
        query = query.filter(
            Venue.name.ilike(f"%{q}%")
        )

    return [
        public_venue_out(v)
        for v in query.order_by(
            Venue.name
        ).all()
    ]


# ==========================================================
# ROUTE 6: CREATE VENUE
# VENUE OWNER ONLY
# ==========================================================

@router.post(
    "/venues",
    status_code=status.HTTP_201_CREATED,
)
def create_venue(
    data: VenueCreateIn,

    db: Session = Depends(get_db),

    current_user: User = Depends(
        require_venue_owner
    ),
):

    city_clean = data.city.strip()

    province_clean = data.province.strip()

    base_lat, base_lng = CARAGA_CITY_COORDS.get(
        city_clean.lower(),
        (8.9475, 125.5406),
    )

    lat = (
        data.latitude
        if data.latitude is not None
        else base_lat + random.uniform(
            -0.004,
            0.004,
        )
    )

    lng = (
        data.longitude
        if data.longitude is not None
        else base_lng + random.uniform(
            -0.004,
            0.004,
        )
    )

    cleaned_types = [
        t.strip()
        for t in data.venue_types
        if t and t.strip()
    ]

    vn_id = _next_venue_id(db)

    final_img = (
        normalize_image_path(data.image_url)
        or f"/static/venues/{vn_id}.png"
    )

    venue = Venue(
        venue_id=vn_id,

        name=data.name.strip(),

        description=(
            data.description.strip()
            if data.description
            and data.description.strip()
            else None
        ),

        address=(
            data.address.strip()
            if data.address
            and data.address.strip()
            else None
        ),

        contact_number=(
            data.contact_number.strip()
            if data.contact_number
            and data.contact_number.strip()
            else None
        ),

        city=city_clean,

        province=province_clean,

        latitude=lat,

        longitude=lng,

        capacity=data.capacity or 0,

        price_range=(
            data.price_range.strip()
            if data.price_range
            and data.price_range.strip()
            else None
        ),

        venue_types=cleaned_types,

        image_url=final_img,

        # ADMIN APPROVAL

        is_active=False,

        approval_status="pending",

        # ACCOUNT OWNERSHIP

        submitted_by_user_id=current_user.id,

        submitted_by_name=current_user.full_name,

        submitted_by_email=current_user.email,
    )

    try:

        db.add(venue)

        db.commit()

        db.refresh(venue)

    except Exception:

        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to save venue submission",
        )

    return venue_out(venue)


# ==========================================================
# ROUTE 7: GET VENUE DETAILS
# ==========================================================

@router.get("/venues/{venue_id}")
def get_venue(
    venue_id: str,

    db: Session = Depends(get_db),
):

    v = db.query(Venue).filter(
        Venue.venue_id == venue_id,
        Venue.approval_status == "approved",
        Venue.is_active.isnot(False),
    ).first()

    if not v:
        raise HTTPException(
            status_code=404,
            detail="Venue not found",
        )

    return public_venue_out(v)


# ==========================================================
# ROUTE 8: GET REVIEWS
# ==========================================================

@router.get("/reviews")
def list_reviews(
    entity_type: str = Query(
        ...,
        description="'vendor' or 'venue'",
    ),

    entity_id: str = Query(
        ...,
        description="For example VN001 or VD001",
    ),

    db: Session = Depends(get_db),
):

    if entity_type not in ("vendor", "venue"):
        raise HTTPException(
            status_code=400,
            detail="Invalid entity type",
        )

    model = (
        Vendor
        if entity_type == "vendor"
        else Venue
    )

    id_col = (
        Vendor.vendor_id
        if entity_type == "vendor"
        else Venue.venue_id
    )

    listing = db.query(model).filter(
        id_col == entity_id,
        model.approval_status == "approved",
    ).first()

    if not listing:
        raise HTTPException(
            status_code=404,
            detail="Listing not found",
        )

    rows = (
        db.query(Review)
        .filter(
            Review.entity_type == entity_type,
            Review.entity_id == entity_id,
        )
        .order_by(Review.review_id)
        .all()
    )

    return [
        review_out(r)
        for r in rows
    ]


# ==========================================================
# ROUTE 9: MY LISTINGS
# BUSINESS OWNER ONLY
# ==========================================================

@router.get("/owner/listings")
def list_my_listings(
    db: Session = Depends(get_db),

    current_user: User = Depends(
        require_business_owner
    ),
):

    vendors = []

    venues = []

    if current_user.role == ROLE_VENDOR_OWNER:

        rows = (
            db.query(Vendor)
            .filter(
                Vendor.submitted_by_user_id
                == current_user.id
            )
            .order_by(Vendor.created_at.desc())
            .all()
        )

        vendors = [
            vendor_out(v)
            for v in rows
        ]

    elif current_user.role == ROLE_VENUE_OWNER:

        rows = (
            db.query(Venue)
            .filter(
                Venue.submitted_by_user_id
                == current_user.id
            )
            .order_by(Venue.created_at.desc())
            .all()
        )

        venues = [
            venue_out(v)
            for v in rows
        ]

    return {
        "vendors": vendors,
        "venues": venues,
    }


# ==========================================================
# ROUTE 10: ADMIN SUBMISSIONS
# ==========================================================

@router.get("/admin/submissions")
def list_admin_submissions(
    entity_type: str | None = Query(
        default=None,
        description="'vendor' or 'venue'",
    ),

    status_filter: str | None = Query(
        default=None,
        description=(
            "'active', 'disabled', 'pending', "
            "'approved', or 'rejected'"
        ),
    ),

    db: Session = Depends(get_db),

    _: User = Depends(require_admin),
):

    items = []

    # ======================================================
    # VENDOR SUBMISSIONS
    # ======================================================

    if entity_type in (
        None,
        "",
        "all",
        "vendor",
    ):

        for v in db.query(Vendor).all():

            active = (
                v.approval_status == "approved"
                and v.is_active is not False
            )

            display_status = (
                (
                    "active"
                    if active
                    else "disabled"
                )
                if v.approval_status == "approved"
                else v.approval_status
            )

            if (
                status_filter not in (
                    None,
                    "",
                    "all",
                )

                and status_filter != display_status

                and status_filter != v.approval_status
            ):
                continue

            details = vendor_out(v)

            items.append({

                "entity_type": "vendor",

                "entity_id": v.vendor_id,

                "name": v.business_name,

                "subtitle": v.category,

                "city": v.city,

                "province": v.province,

                "image_url": details["image_url"],

                "is_active": active,

                "approval_status": v.approval_status,

                "details": details,

                "submitted_by_user_id":
                    v.submitted_by_user_id,

                "submitted_by_name": (
                    v.submitted_by_name
                    or "Seed / System"
                ),

                "submitted_by_email":
                    v.submitted_by_email,

                "created_at": (
                    v.created_at.isoformat()
                    if v.created_at
                    else None
                ),
            })

    # ======================================================
    # VENUE SUBMISSIONS
    # ======================================================

    if entity_type in (
        None,
        "",
        "all",
        "venue",
    ):

        for v in db.query(Venue).all():

            active = (
                v.approval_status == "approved"
                and v.is_active is not False
            )

            display_status = (
                (
                    "active"
                    if active
                    else "disabled"
                )

                if v.approval_status == "approved"

                else v.approval_status
            )

            if (
                status_filter not in (
                    None,
                    "",
                    "all",
                )

                and status_filter != display_status

                and status_filter != v.approval_status
            ):
                continue

            details = venue_out(v)

            items.append({

                "entity_type": "venue",

                "entity_id": v.venue_id,

                "name": v.name,

                "subtitle": (
                    ", ".join(v.venue_types or [])
                    or "Event Venue"
                ),

                "city": v.city,

                "province": v.province,

                "image_url": details["image_url"],

                "is_active": active,

                "approval_status": v.approval_status,

                "details": details,

                "submitted_by_user_id":
                    v.submitted_by_user_id,

                "submitted_by_name": (
                    v.submitted_by_name
                    or "Seed / System"
                ),

                "submitted_by_email":
                    v.submitted_by_email,

                "created_at": (
                    v.created_at.isoformat()
                    if v.created_at
                    else None
                ),
            })

    items.sort(
        key=lambda x: x["created_at"] or "",
        reverse=True,
    )

    return items


# ==========================================================
# ROUTE 11: ADMIN ENABLE / DISABLE VENDOR
# ==========================================================

@router.patch("/admin/vendors/{vendor_id}/toggle")
def toggle_vendor_active(
    vendor_id: str,

    db: Session = Depends(get_db),

    _: User = Depends(require_admin),
):

    v = (
        db.query(Vendor)
        .filter(
            Vendor.vendor_id == vendor_id
        )
        .with_for_update()
        .first()
    )

    if not v:
        raise HTTPException(
            status_code=404,
            detail="Vendor not found",
        )

    if v.approval_status != "approved":
        raise HTTPException(
            status_code=409,
            detail=(
                "Approve the submission "
                "before enabling it"
            ),
        )

    current = (
        v.is_active
        if v.is_active is not None
        else True
    )

    v.is_active = not current

    try:

        db.commit()

        db.refresh(v)

    except Exception:

        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to update vendor status",
        )

    return {
        "entity_type": "vendor",
        "entity_id": v.vendor_id,
        "is_active": v.is_active,
        "approval_status": v.approval_status,
    }


# ==========================================================
# ROUTE 12: ADMIN DELETE VENDOR
# ==========================================================

@router.delete("/admin/vendors/{vendor_id}")
def delete_vendor(
    vendor_id: str,

    db: Session = Depends(get_db),

    _: User = Depends(require_admin),
):

    v = (
        db.query(Vendor)
        .filter(
            Vendor.vendor_id == vendor_id
        )
        .with_for_update()
        .first()
    )

    if not v:
        raise HTTPException(
            status_code=404,
            detail="Vendor not found",
        )

    try:

        # Delete the vendor's associated reviews.

        db.query(Review).filter(

            Review.entity_type == "vendor",

            Review.entity_id == vendor_id,

        ).delete()

        # Delete the vendor record.

        db.delete(v)

        db.commit()

    except Exception:

        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to delete vendor",
        )

    return {
        "deleted": True,
        "entity_type": "vendor",
        "entity_id": vendor_id,
    }


# ==========================================================
# ROUTE 13: ADMIN ENABLE / DISABLE VENUE
# ==========================================================

@router.patch("/admin/venues/{venue_id}/toggle")
def toggle_venue_active(
    venue_id: str,

    db: Session = Depends(get_db),

    _: User = Depends(require_admin),
):

    v = (
        db.query(Venue)
        .filter(
            Venue.venue_id == venue_id
        )
        .with_for_update()
        .first()
    )

    if not v:
        raise HTTPException(
            status_code=404,
            detail="Venue not found",
        )

    if v.approval_status != "approved":
        raise HTTPException(
            status_code=409,
            detail=(
                "Approve the submission "
                "before enabling it"
            ),
        )

    current = (
        v.is_active
        if v.is_active is not None
        else True
    )

    v.is_active = not current

    try:

        db.commit()

        db.refresh(v)

    except Exception:

        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to update venue status",
        )

    return {
        "entity_type": "venue",
        "entity_id": v.venue_id,
        "is_active": v.is_active,
        "approval_status": v.approval_status,
    }


# ==========================================================
# ROUTE 14: ADMIN DELETE VENUE
# ==========================================================

@router.delete("/admin/venues/{venue_id}")
def delete_venue(
    venue_id: str,

    db: Session = Depends(get_db),

    _: User = Depends(require_admin),
):

    v = (
        db.query(Venue)
        .filter(
            Venue.venue_id == venue_id
        )
        .with_for_update()
        .first()
    )

    if not v:
        raise HTTPException(
            status_code=404,
            detail="Venue not found",
        )

    try:

        # Delete the venue's associated reviews.

        db.query(Review).filter(

            Review.entity_type == "venue",

            Review.entity_id == venue_id,

        ).delete()

        # Delete the venue record.

        db.delete(v)

        db.commit()

    except Exception:

        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to delete venue",
        )

    return {
        "deleted": True,
        "entity_type": "venue",
        "entity_id": venue_id,
    }


# ==========================================================
# ROUTE 15: ADMIN APPROVE / REJECT SUBMISSION
# WITH GMAIL NOTIFICATION
# ==========================================================

@router.patch(
    "/admin/submissions/{entity_type}/{entity_id}/decision"
)
def decide_submission(
    entity_type: str,

    entity_id: str,

    data: ApprovalDecision,

    background_tasks: BackgroundTasks,

    db: Session = Depends(get_db),

    _: User = Depends(require_admin),
):

    if entity_type not in (
        "vendor",
        "venue",
    ):
        raise HTTPException(
            status_code=400,
            detail="Invalid submission type",
        )

    if data.decision not in (
        "approved",
        "rejected",
    ):
        raise HTTPException(
            status_code=400,
            detail="Invalid approval decision",
        )

    model = (
        Vendor
        if entity_type == "vendor"
        else Venue
    )

    id_col = (
        Vendor.vendor_id
        if entity_type == "vendor"
        else Venue.venue_id
    )

    listing = (
        db.query(model)
        .filter(
            id_col == entity_id
        )
        .with_for_update()
        .first()
    )

    if not listing:
        raise HTTPException(
            status_code=404,
            detail="Submission not found",
        )

    if listing.approval_status != "pending":
        raise HTTPException(
            status_code=409,
            detail=(
                "Only pending submissions can be reviewed. "
                "Refresh the admin panel."
            ),
        )

    # ======================================================
    # UPDATE APPROVAL STATUS
    # ======================================================

    listing.approval_status = data.decision

    listing.is_active = (
        data.decision == "approved"
    )

    try:

        db.commit()

        db.refresh(listing)

    except Exception:

        db.rollback()

        raise HTTPException(
            status_code=500,
            detail="Unable to update submission decision",
        )

    # ======================================================
    # AUTOMATIC GMAIL NOTIFICATION
    # ======================================================

    listing_name = (
        listing.business_name
        if entity_type == "vendor"
        else listing.name
    )

    background_tasks.add_task(
        send_submission_email,

        listing.submitted_by_email,

        listing.submitted_by_name,

        entity_type,

        entity_id,

        listing_name,

        data.decision,
    )

    return {
        "entity_type": entity_type,
        "entity_id": entity_id,
        "approval_status": listing.approval_status,
        "is_active": listing.is_active,
    }


# ==========================================================
# ROUTE REGISTRATION CHECK
# ==========================================================

logger.info(
    "Data router loaded with %s routes",
    len(router.routes),
)