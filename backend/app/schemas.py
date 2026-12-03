from datetime import datetime
from typing import Any, List, Literal, Optional
from pydantic import BaseModel, ConfigDict, EmailStr, Field


# ==========================================
# USER & AUTH SCHEMAS
# ==========================================

PublicRole = Literal["user", "vendor_owner", "venue_owner"]


class UserCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: str = Field(min_length=8, max_length=72)
    role: PublicRole = "user"


class LoginIn(BaseModel):
    email: EmailStr
    password: str


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    full_name: str
    email: EmailStr
    role: str


class Token(BaseModel):
    access_token: str
    token_type: str = "bearer"
    full_name: Optional[str] = None
    email: Optional[str] = None


# ==========================================
# VENDOR SCHEMAS
# ==========================================

class VendorBase(BaseModel):
    business_name: str
    description: Optional[str] = None
    category: str
    city: Optional[str] = None
    province: Optional[str] = None
    latitude: float
    longitude: float
    contact_email: Optional[str] = None
    contact_number: Optional[str] = None
    is_verified: bool = False
    is_active: bool = True
    image_url: Optional[str] = None


class VendorCreate(VendorBase):
    pass


class VendorOut(VendorBase):
    model_config = ConfigDict(from_attributes=True)

    vendor_id: str
    approval_status: str = "approved"
    submitted_by_user_id: Optional[int] = None
    submitted_by_name: Optional[str] = None
    submitted_by_email: Optional[str] = None
    created_at: Optional[datetime] = None


# ==========================================
# VENUE SCHEMAS
# ==========================================

class VenueBase(BaseModel):
    name: str
    description: Optional[str] = None
    address: Optional[str] = None
    contact_number: Optional[str] = None
    city: Optional[str] = None
    province: Optional[str] = None
    latitude: float
    longitude: float
    capacity: int = 0
    price_range: Optional[str] = None
    venue_types: Optional[List[str]] = None
    image_url: Optional[str] = None
    is_active: bool = True


class VenueCreate(VenueBase):
    pass


class VenueOut(VenueBase):
    model_config = ConfigDict(from_attributes=True)

    venue_id: str
    approval_status: str = "approved"
    submitted_by_user_id: Optional[int] = None
    submitted_by_name: Optional[str] = None
    submitted_by_email: Optional[str] = None
    created_at: Optional[datetime] = None
