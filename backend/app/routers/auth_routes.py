import os
import secrets
import smtplib
import time
import uuid
from threading import RLock

from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from typing import Literal

from dotenv import load_dotenv

load_dotenv()

import jwt

from fastapi import (
    APIRouter,
    Depends,
    HTTPException,
    Request,
    status,
)

from fastapi.security import (
    HTTPAuthorizationCredentials,
    HTTPBearer,
)

from pydantic import BaseModel, EmailStr, Field
from sqlalchemy.orm import Session

from app.auth import (
    ALGORITHM,
    SECRET_KEY,
    create_access_token,
    hash_password,
    verify_password,
)

from app.database import get_db

from app.models import (
    User,
    ROLE_CUSTOMER,
    ROLE_VENDOR_OWNER,
    ROLE_VENUE_OWNER,
    ROLE_ADMIN,
    PUBLIC_REGISTRATION_ROLES,
)

from app.schemas import Token, UserOut


router = APIRouter(
    prefix="/auth",
    tags=["auth"],
)

bearer_scheme = HTTPBearer(auto_error=False)


# ==========================================================
# OTP CONFIGURATION
# ==========================================================

OTP_CACHE = {}
OTP_EXPIRY_SECONDS = 300
OTP_MAX_ATTEMPTS = 3
OTP_RESEND_COOLDOWN = 60
OTP_SEND_WINDOW = 900
OTP_MAX_SENDS = 4

OTP_SEND_HISTORY = {}
OTP_LOCK = RLock()


def _issue_otp(email, purpose):
    key = (
        email
        if purpose == "registration"
        else f"reset:{email}"
    )

    with OTP_LOCK:
        now = time.time()

        history = [
            t for t in OTP_SEND_HISTORY.get(key, [])
            if now - t < OTP_SEND_WINDOW
        ]

        if history and now - history[-1] < OTP_RESEND_COOLDOWN:
            remaining = max(
                1,
                int(
                    OTP_RESEND_COOLDOWN
                    - (now - history[-1])
                ) + 1
            )

            raise HTTPException(
                429,
                f"Please wait {remaining}s before resending OTP."
            )

        if len(history) >= OTP_MAX_SENDS:
            raise HTTPException(
                429,
                "OTP resend limit reached. Try again later."
            )

        OTP_SEND_HISTORY[key] = history + [now]

        OTP_CACHE.pop(key, None)

        code = str(
            100000 + secrets.randbelow(900000)
        )

        OTP_CACHE[key] = {
            "hash": hash_password(code),
            "expires_at": now + OTP_EXPIRY_SECONDS,
            "attempts": 0,
        }

    try:
        send_otp_email(
            email,
            code,
            purpose=purpose
        )

    except Exception:
        with OTP_LOCK:
            if OTP_SEND_HISTORY.get(key, [])[-1:] == [now]:
                OTP_CACHE.pop(key, None)

        raise HTTPException(
            503,
            "Unable to send verification email. Try again later."
        )


def _check_otp(key, code, *, consume=False):
    with OTP_LOCK:
        cached = OTP_CACHE.get(key)

        if (
            not cached
            or time.time() >= cached["expires_at"]
        ):
            OTP_CACHE.pop(key, None)

            raise HTTPException(
                400,
                "OTP has expired. Please request a new one."
            )

        code = code.strip()

        if (
            len(code) != 6
            or not code.isascii()
            or not code.isdigit()
            or not verify_password(
                code,
                cached["hash"]
            )
        ):
            cached["attempts"] += 1

            if cached["attempts"] >= OTP_MAX_ATTEMPTS:
                OTP_CACHE.pop(key, None)

                raise HTTPException(
                    400,
                    "Too many incorrect OTP attempts. Request a new code."
                )

            raise HTTPException(
                400,
                "Invalid OTP code. Please check your email."
            )

        if consume:
            OTP_CACHE.pop(key, None)



# ==========================================================
# LOGIN SECURITY AND IP BLOCKING
# ==========================================================

LOGIN_ATTEMPTS = {}
DUMMY_PASSWORD_HASH = hash_password(secrets.token_urlsafe(32))

IP_FAILURES: dict[str, list[float]] = {}
IP_BLOCKED_UNTIL: dict[str, float] = {}

IP_WINDOW_SECONDS = 600
IP_BLOCK_THRESHOLD = 10


# ==========================================================
# CAPTCHA CONFIGURATION
# ==========================================================

CAPTCHA_CACHE: dict[str, dict] = {}

CAPTCHA_EXPIRY_SECONDS = 300

CAPTCHA_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"


# ==========================================================
# SECURITY QUESTIONS BANK
# ==========================================================

SECURITY_QUESTIONS_BANK = [
    "What was the name of your first pet?",
    "In what city were you born?",
    "What is your mother's maiden name?",
    "What was the name of your elementary school?",
    "What is your favorite local food?",
    "What was the model of your first mobile phone?",
    "What street did you grow up on?",
    "What is the name of your childhood best friend?",
]


# ==========================================================
# REQUEST SCHEMAS
# ==========================================================

class SecurityQuestionItem(BaseModel):
    question: str

    answer: str = Field(
        ...,
        min_length=1,
        max_length=200,
    )


class SendOtpRequest(BaseModel):
    email: EmailStr


class VerifyOtpAndRegisterRequest(BaseModel):
    email: EmailStr
    otp: str

    full_name: str = Field(
        ...,
        min_length=1,
        max_length=50,
    )

    password: str = Field(
        ...,
        min_length=8,
    )

    security_questions: list[SecurityQuestionItem] = Field(
        ...,
        min_length=3,
        max_length=3,
    )

    captcha_id: str
    captcha_answer: str

    # ======================================================
    # ROLE-BASED REGISTRATION
    #
    # user         = Customer
    # vendor_owner = Vendor Owner
    # venue_owner  = Venue Owner
    #
    # Admin is NOT allowed in public registration.
    #
    # Default remains "user" for compatibility with
    # the existing Flutter application.
    # ======================================================

    role: Literal[
        "user",
        "vendor_owner",
        "venue_owner",
    ] = ROLE_CUSTOMER


class VerifyResetOtpRequest(BaseModel):
    email: EmailStr
    otp: str


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp: str

    new_password: str = Field(
        ...,
        min_length=8,
    )


class EmailOnlyRequest(BaseModel):
    email: EmailStr


class ResetPasswordWithQuestionsRequest(BaseModel):
    email: EmailStr

    answers: list[SecurityQuestionItem] = Field(
        ...,
        min_length=3,
        max_length=3,
    )

    new_password: str = Field(
        ...,
        min_length=8,
    )

    captcha_id: str
    captcha_answer: str


class LoginWithCaptchaIn(BaseModel):
    email: EmailStr
    password: str
    captcha_id: str
    captcha_answer: str


# ==========================================================
# CLIENT IP ADDRESS
# ==========================================================

def _get_client_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for")

    if forwarded:
        return forwarded.split(",")[0].strip()

    return (
        request.client.host
        if request.client
        else "unknown"
    )


# ==========================================================
# RECORD FAILED LOGIN ATTEMPTS BY IP
# ==========================================================

def _record_ip_failure(
    client_ip: str,
    now: float,
) -> None:

    timestamps = [
        t
        for t in IP_FAILURES.get(client_ip, [])
        if now - t < IP_WINDOW_SECONDS
    ]

    timestamps.append(now)

    IP_FAILURES[client_ip] = timestamps

    if len(timestamps) >= IP_BLOCK_THRESHOLD:

        IP_BLOCKED_UNTIL[client_ip] = (
            now + IP_WINDOW_SECONDS
        )


# ==========================================================
# CAPTCHA VERIFICATION
# ==========================================================

def _verify_captcha_or_raise(
    captcha_id: str,
    captcha_answer: str,
) -> None:

    cid = (captcha_id or "").strip()

    ans = (
        (captcha_answer or "")
        .strip()
        .upper()
    )

    # CAPTCHA is single-use.

    cached = CAPTCHA_CACHE.pop(cid, None)

    if (
        not cached
        or time.time() > cached["expires_at"]
    ):
        raise HTTPException(
            status_code=400,
            detail=(
                "CAPTCHA expired. "
                "Please refresh and try again."
            ),
        )

    if cached["code"] != ans:

        raise HTTPException(
            status_code=400,
            detail=(
                "Incorrect CAPTCHA code. "
                "Please try again."
            ),
        )


# ==========================================================
# VALIDATE AND HASH SECURITY QUESTIONS
# ==========================================================

def _validate_and_hash_questions(
    items: list[SecurityQuestionItem],
) -> list[dict]:

    if len(items) != 3:

        raise HTTPException(
            status_code=400,
            detail=(
                "Please select and answer exactly "
                "3 security questions."
            ),
        )

    chosen = [
        item.question.strip()
        for item in items
    ]

    if len(set(chosen)) != 3:

        raise HTTPException(
            status_code=400,
            detail=(
                "Please choose 3 different "
                "security questions."
            ),
        )

    for q in chosen:

        if q not in SECURITY_QUESTIONS_BANK:

            raise HTTPException(
                status_code=400,
                detail=f"Invalid security question: {q}",
            )

    stored = []

    for item in items:

        ans_clean = (
            item.answer
            .strip()
            .lower()
        )

        if not ans_clean:

            raise HTTPException(
                status_code=400,
                detail=(
                    "All 3 security question "
                    "answers are required."
                ),
            )

        stored.append({
            "question": item.question.strip(),
            "answer_hash": hash_password(ans_clean),
        })

    return stored


# ==========================================================
# GMAIL OTP EMAIL SERVICE
# ==========================================================

def send_otp_email(
    to_email: str,
    otp_code: str,
    purpose: str = "registration",
):

    smtp_server = os.getenv(
        "SMTP_SERVER",
        "smtp.gmail.com",
    )

    smtp_port = int(
        os.getenv("SMTP_PORT", 587)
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

        print(
            "\n[BACKEND ERROR] SMTP_USER o "
            "SMTP_PASSWORD wala makit-i sa .env!"
        )

        raise HTTPException(
            status_code=500,
            detail=(
                "Email service not configured. "
                "Please add SMTP_USER and "
                "SMTP_PASSWORD in .env"
            ),
        )

    is_reset = purpose == "reset"

    subject = (
        f"{otp_code} is your Venue Vendor Finder "
        "Password Reset Code"
        if is_reset
        else
        f"{otp_code} is your Venue Vendor Finder "
        "Verification Code"
    )

    intro_text = (
        "You requested a password reset. "
        "Please use the following 6-digit "
        "verification code to set a new password:"
        if is_reset
        else
        "Hello! Thank you for registering. "
        "Please use the following verification code "
        "to complete your account registration:"
    )

    msg = MIMEMultipart("alternative")

    msg["Subject"] = subject

    msg["From"] = (
        f"Venue Vendor Finder <{smtp_user}>"
    )

    msg["To"] = to_email

    html_content = f"""
    <div style="
        font-family: Arial, sans-serif;
        max-width: 520px;
        margin: 0 auto;
        padding: 24px;
        border: 1px solid #e0e0e0;
        border-radius: 12px;
        background-color: #ffffff;
    ">

        <h2 style="
            color: #0B6E69;
            margin-top: 0;
        ">
            Venue Vendor Finder
        </h2>

        <p style="
            color: #4b5563;
            font-size: 15px;
        ">
            {intro_text}
        </p>

        <div style="
            text-align: center;
            margin: 30px 0;
        ">

            <span style="
                font-size: 32px;
                font-weight: bold;
                letter-spacing: 6px;
                color: #0B6E69;
                background: #e6f4f2;
                padding: 12px 28px;
                border-radius: 8px;
                display: inline-block;
            ">
                {otp_code}
            </span>

        </div>

        <p style="
            color: #6b7280;
            font-size: 13px;
        ">

            This code will expire in
            <strong>{OTP_EXPIRY_SECONDS // 60} minutes</strong>.

            If you didn't request this,
            please ignore this email.

        </p>

        <hr style="
            border: none;
            border-top: 1px solid #f3f4f6;
            margin: 20px 0;
        " />

        <p style="
            color: #9ca3af;
            font-size: 11px;
            text-align: center;
        ">

            Region XIII &bull;
            Caraga Event Directory &bull;
            Automated System Email

        </p>

    </div>
    """

    msg.attach(
        MIMEText(html_content, "html")
    )

    with smtplib.SMTP(
        smtp_server,
        smtp_port,
        timeout=15,
    ) as server:

        server.starttls()

        server.login(
            smtp_user,
            smtp_password,
        )

        server.send_message(msg)


# ==========================================================
# GENERATE CAPTCHA
# ==========================================================

@router.get("/captcha")
def generate_captcha():

    code = "".join(
        secrets.choice(CAPTCHA_CHARS)
        for _ in range(6)
    )

    captcha_id = uuid.uuid4().hex

    CAPTCHA_CACHE[captcha_id] = {
        "code": code,
        "expires_at": (
            time.time() + CAPTCHA_EXPIRY_SECONDS
        ),
    }

    return {
        "captcha_id": captcha_id,
        "challenge": code,
        "expires_in": CAPTCHA_EXPIRY_SECONDS,
    }


# ==========================================================
# GET SECURITY QUESTIONS BANK
# ==========================================================

@router.get("/security-questions")
def get_security_questions_bank():

    return {
        "questions": SECURITY_QUESTIONS_BANK,
        "required_count": 3,
    }


# ==========================================================
# SEND REGISTRATION OTP
# ==========================================================

@router.post("/send-otp")
def send_otp(
    data: SendOtpRequest,
    db: Session = Depends(get_db),
):

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    existing = db.query(User).filter(
        User.email == email_clean
    ).first()

    if existing:

        raise HTTPException(
            status_code=409,
            detail="Email is already registered",
        )

    _issue_otp(email_clean, "registration")

    return {
        "message": "OTP sent successfully to email",
        "email": email_clean,
    }


# ==========================================================
# VERIFY OTP AND REGISTER ACCOUNT
# WITH ROLE-BASED ACCESS CONTROL
# ==========================================================

@router.post(
    "/verify-otp-and-register",
    response_model=UserOut,
    status_code=status.HTTP_201_CREATED,
)
def verify_otp_and_register(
    data: VerifyOtpAndRegisterRequest,
    db: Session = Depends(get_db),
):

    # ======================================================
    # VALIDATE PUBLIC ACCOUNT ROLE
    # ======================================================

    if data.role not in PUBLIC_REGISTRATION_ROLES:

        raise HTTPException(
            status_code=403,
            detail="Invalid registration role",
        )

    # ======================================================
    # VERIFY CAPTCHA
    # ======================================================

    _verify_captcha_or_raise(
        data.captcha_id,
        data.captcha_answer,
    )

    # ======================================================
    # VALIDATE SECURITY QUESTIONS
    # ======================================================

    hashed_questions = (
        _validate_and_hash_questions(
            data.security_questions
        )
    )

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    # ======================================================
    # VERIFY EMAIL OTP
    # ======================================================

    _check_otp(email_clean, data.otp, consume=True)

    # ======================================================
    # CHECK DUPLICATE EMAIL
    # ======================================================

    existing = db.query(User).filter(
        User.email == email_clean
    ).first()

    if existing:

        raise HTTPException(
            status_code=409,
            detail="Email already registered",
        )

    # ======================================================
    # SAVE ACCOUNT WITH SELECTED ROLE
    # ======================================================

    user = User(
        full_name=data.full_name.strip(),
        email=email_clean,
        hashed_password=hash_password(
            data.password
        ),
        security_questions=hashed_questions,

        # NEW RBAC IMPLEMENTATION

        role=data.role,
    )

    db.add(user)

    db.commit()

    db.refresh(user)

    return user


# ==========================================================
# FORGOT PASSWORD - SEND RESET OTP
# ==========================================================

@router.post("/send-reset-otp")
def send_reset_otp(
    data: SendOtpRequest,
    db: Session = Depends(get_db),
):

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    user = db.query(User).filter(
        User.email == email_clean
    ).first()

    if not user:

        raise HTTPException(
            status_code=404,
            detail=(
                "No account found with "
                "that email address"
            ),
        )

    _issue_otp(email_clean, "reset")

    return {
        "message": (
            "Password reset code sent to email"
        ),
        "email": email_clean,
    }


# ==========================================================
# VERIFY PASSWORD RESET OTP
# ==========================================================

@router.post("/verify-reset-otp")
def verify_reset_otp(
    data: VerifyResetOtpRequest,
):

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    _check_otp(f"reset:{email_clean}", data.otp)

    return {
        "message": "OTP verified",
    }


# ==========================================================
# RESET PASSWORD USING OTP
# ==========================================================

@router.post("/reset-password")
def reset_password(
    data: ResetPasswordRequest,
    db: Session = Depends(get_db),
):

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    _check_otp(f"reset:{email_clean}", data.otp, consume=True)

    user = db.query(User).filter(
        User.email == email_clean
    ).first()

    if not user:

        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    # Only update password.
    # Existing account role remains unchanged.

    user.hashed_password = hash_password(
        data.new_password
    )

    db.commit()

    LOGIN_ATTEMPTS.pop(
        email_clean,
        None,
    )

    return {
        "message": "Password updated successfully",
    }


# ==========================================================
# GET USER'S REGISTERED SECURITY QUESTIONS
# ==========================================================

@router.post("/user-security-questions")
def get_user_security_questions(
    data: EmailOnlyRequest,
    db: Session = Depends(get_db),
):

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    user = db.query(User).filter(
        User.email == email_clean
    ).first()

    if not user:

        raise HTTPException(
            status_code=404,
            detail=(
                "No account found with "
                "that email address"
            ),
        )

    if (
        not user.security_questions
        or len(user.security_questions) < 3
    ):

        raise HTTPException(
            status_code=400,
            detail=(
                "This account has not set up "
                "3 security questions yet."
            ),
        )

    return {
        "questions": [
            item["question"]
            for item in user.security_questions
        ],
    }


# ==========================================================
# RESET PASSWORD USING SECURITY QUESTIONS
# ==========================================================

@router.post("/reset-password-with-questions")
def reset_password_with_questions(
    data: ResetPasswordWithQuestionsRequest,
    db: Session = Depends(get_db),
):

    _verify_captcha_or_raise(
        data.captcha_id,
        data.captcha_answer,
    )

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    user = db.query(User).filter(
        User.email == email_clean
    ).first()

    if not user:

        raise HTTPException(
            status_code=404,
            detail="User not found",
        )

    if (
        not user.security_questions
        or len(user.security_questions) < 3
    ):

        raise HTTPException(
            status_code=400,
            detail=(
                "Security questions not "
                "configured for this account."
            ),
        )

    stored_map = {
        item["question"]: item["answer_hash"]
        for item in user.security_questions
    }

    # ======================================================
    # SECURITY FIX:
    # Require all three different registered questions.
    # Prevent duplicate answers from bypassing verification.
    # ======================================================

    chosen = [
        ans.question.strip()
        for ans in data.answers
    ]

    if (
        len(set(chosen)) != 3
        or set(chosen) != set(stored_map)
    ):

        raise HTTPException(
            status_code=400,
            detail=(
                "Please answer all 3 different "
                "registered security questions."
            ),
        )

    for ans in data.answers:

        q = ans.question.strip()

        expected_hash = stored_map.get(q)

        if (
            not expected_hash
            or not verify_password(
                ans.answer.strip().lower(),
                expected_hash,
            )
        ):

            raise HTTPException(
                status_code=400,
                detail=(
                    "One or more security answers "
                    "are incorrect."
                ),
            )

    user.hashed_password = hash_password(
        data.new_password
    )

    db.commit()

    LOGIN_ATTEMPTS.pop(
        email_clean,
        None,
    )

    return {
        "message": "Password updated successfully",
    }


# ==========================================================
# LEGACY REGISTRATION ENDPOINT
#
# Keep the endpoint for compatibility, but require
# the same OTP, CAPTCHA, security questions and
# role validation as the main registration endpoint.
#
# This prevents unverified account registration.
# ==========================================================

@router.post(
    "/register",
    response_model=UserOut,
    status_code=status.HTTP_201_CREATED,
)
def register(
    data: VerifyOtpAndRegisterRequest,
    db: Session = Depends(get_db),
):

    return verify_otp_and_register(
        data,
        db,
    )


# ==========================================================
# LOGIN ENDPOINT
# CAPTCHA + ACCOUNT LOCKOUT + IP BLOCKING
# ==========================================================

@router.post(
    "/login",
    response_model=Token,
)
def login(
    data: LoginWithCaptchaIn,
    request: Request,
    db: Session = Depends(get_db),
):

    now = time.time()

    client_ip = _get_client_ip(request)

    # ======================================================
    # STEP 1: CHECK IP BLOCK
    # ======================================================

    ip_blocked_until = IP_BLOCKED_UNTIL.get(
        client_ip,
        0.0,
    )

    if now < ip_blocked_until:

        remaining = int(
            ip_blocked_until - now
        ) + 1

        mins, secs = divmod(
            remaining,
            60,
        )

        raise HTTPException(
            status_code=429,
            detail=(
                "IP temporarily blocked due to "
                "too many failed attempts. "
                f"Try again in {mins}m {secs}s."
            ),
        )

    # ======================================================
    # STEP 2: VERIFY CAPTCHA
    # ======================================================

    _verify_captcha_or_raise(
        data.captcha_id,
        data.captcha_answer,
    )

    # ======================================================
    # STEP 3: CHECK ACCOUNT LOCKOUT
    # ======================================================

    email_clean = (
        data.email
        .strip()
        .lower()
    )

    tracker = LOGIN_ATTEMPTS.get(
        email_clean,
        {
            "failures": 0,
            "locked_until": 0.0,
        },
    )

    if now < tracker["locked_until"]:

        remaining = int(
            tracker["locked_until"] - now
        ) + 1

        raise HTTPException(
            status_code=429,
            detail=(
                "Too many failed log-ins. "
                f"Try again in {remaining}s."
            ),
        )

    # ======================================================
    # STEP 4: FIND USER ACCOUNT
    # ======================================================

    user = db.query(User).filter(
        User.email == email_clean
    ).first()

    password_ok = verify_password(
        data.password,
        user.hashed_password if user else DUMMY_PASSWORD_HASH,
    )

    if not user or not password_ok:

        _record_ip_failure(
            client_ip,
            now,
        )

        failures = tracker["failures"] + 1

        lock_seconds = 0

        if failures == 3:

            lock_seconds = 15

        elif failures == 6:

            lock_seconds = 30

        elif (
            failures >= 9
            and failures % 3 == 0
        ):

            lock_seconds = 60

        LOGIN_ATTEMPTS[email_clean] = {
            "failures": failures,

            "locked_until": (
                now + lock_seconds
                if lock_seconds > 0
                else 0.0
            ),
        }

        if now < IP_BLOCKED_UNTIL.get(
            client_ip,
            0.0,
        ):

            raise HTTPException(
                status_code=429,
                detail=(
                    "Too many failed login attempts "
                    "from this IP. Blocked for "
                    "10 minutes."
                ),
            )

        if lock_seconds > 0:

            raise HTTPException(
                status_code=429,
                detail=(
                    "Too many failed log-ins. "
                    f"Try again in {lock_seconds}s."
                ),
            )

        raise HTTPException(
            status_code=401,
            detail="Invalid email or password",
        )

    # ======================================================
    # STEP 6: SUCCESSFUL LOGIN
    # ======================================================

    LOGIN_ATTEMPTS.pop(
        email_clean,
        None,
    )

    # The JWT includes the role stored in PostgreSQL.

    return Token(
        access_token=create_access_token(
            user.id,
            user.role,
        ),

        full_name=user.full_name,
        email=user.email,
    )


# ==========================================================
# AUTH DEPENDENCIES
# ==========================================================

def get_optional_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(
        bearer_scheme
    ),

    db: Session = Depends(get_db),
) -> User | None:

    if credentials is None:

        return None

    try:

        payload = jwt.decode(
            credentials.credentials,
            SECRET_KEY,
            algorithms=[ALGORITHM],
        )

        user_id = int(payload["sub"])

    except (
        jwt.PyJWTError,
        KeyError,
        TypeError,
        ValueError,
    ):

        return None

    return db.query(User).filter(
        User.id == user_id
    ).first()


# ==========================================================
# GET AUTHENTICATED CURRENT USER
# ==========================================================

def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(
        bearer_scheme
    ),

    db: Session = Depends(get_db),
) -> User:

    if credentials is None:

        raise HTTPException(
            status_code=401,
            detail="Login required",
        )

    try:

        payload = jwt.decode(
            credentials.credentials,
            SECRET_KEY,
            algorithms=[ALGORITHM],
        )

        user_id = int(payload["sub"])

    except (
        jwt.PyJWTError,
        KeyError,
        TypeError,
        ValueError,
    ):

        raise HTTPException(
            status_code=401,
            detail="Invalid or expired token",
        )

    # Retrieve the latest account information
    # directly from PostgreSQL.

    user = db.query(User).filter(
        User.id == user_id
    ).first()

    if not user:

        raise HTTPException(
            status_code=401,
            detail="User not found",
        )

    return user


# ==========================================================
# ROLE-BASED ACCESS CONTROL (RBAC)
#
# These dependencies will be used in:
#
# data_routes.py
# reviews_routes.py
#
# Authorization is checked using the user's
# current database role, not a role supplied
# by the Flutter frontend.
# ==========================================================


# ==========================================================
# ADMINISTRATOR ONLY
# ==========================================================

def require_admin(
    current_user: User = Depends(
        get_current_user
    ),
) -> User:

    if current_user.role != ROLE_ADMIN:

        raise HTTPException(
            status_code=403,
            detail="Admin access required",
        )

    return current_user


# ==========================================================
# CUSTOMER ONLY
#
# Used for submitting reviews and ratings.
# ==========================================================

def require_customer(
    current_user: User = Depends(
        get_current_user
    ),
) -> User:

    if current_user.role != ROLE_CUSTOMER:

        raise HTTPException(
            status_code=403,
            detail="Customer access required",
        )

    return current_user


# ==========================================================
# VENDOR OWNER ONLY
#
# Used for submitting vendor businesses.
# ==========================================================

def require_vendor_owner(
    current_user: User = Depends(
        get_current_user
    ),
) -> User:

    if current_user.role != ROLE_VENDOR_OWNER:

        raise HTTPException(
            status_code=403,
            detail="Vendor owner access required",
        )

    return current_user


# ==========================================================
# VENUE OWNER ONLY
#
# Used for submitting event venues.
# ==========================================================

def require_venue_owner(
    current_user: User = Depends(
        get_current_user
    ),
) -> User:

    if current_user.role != ROLE_VENUE_OWNER:

        raise HTTPException(
            status_code=403,
            detail="Venue owner access required",
        )

    return current_user


# ==========================================================
# BUSINESS OWNER ONLY
#
# Supports both vendor and venue owners.
# Used for shared owner functionality such
# as My Listings.
# ==========================================================

def require_business_owner(
    current_user: User = Depends(
        get_current_user
    ),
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
# GET CURRENT ACCOUNT PROFILE
#
# Returns the user's current role to Flutter.
# Existing UserOut schema already contains role.
# ==========================================================

@router.get(
    "/me",
    response_model=UserOut,
)
def me(
    current_user: User = Depends(
        get_current_user
    ),
):

    return current_user