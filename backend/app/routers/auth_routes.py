import os
import random
import smtplib
import time
import uuid
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText

from dotenv import load_dotenv

load_dotenv()

import jwt
from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy.orm import Session

from app.auth import ALGORITHM, SECRET_KEY, create_access_token, hash_password, verify_password
from app.database import get_db
from app.models import User
from app.schemas import Token, UserCreate, UserOut

router = APIRouter(prefix="/auth", tags=["auth"])

bearer_scheme = HTTPBearer(auto_error=False)

OTP_CACHE = {}
OTP_EXPIRY_SECONDS = 600

# In-memory per-email lockout tracker: { "email": {"failures": int, "locked_until": float} }
LOGIN_ATTEMPTS = {}

# In-memory IP block tracker (10 failures in 10 minutes across any account -> block IP for 10 mins)
IP_FAILURES: dict[str, list[float]] = {}
IP_BLOCKED_UNTIL: dict[str, float] = {}
IP_WINDOW_SECONDS = 600
IP_BLOCK_THRESHOLD = 10

# In-memory CAPTCHA store: { "captcha_id": {"code": str, "expires_at": float} }
CAPTCHA_CACHE: dict[str, dict] = {}
CAPTCHA_EXPIRY_SECONDS = 300
CAPTCHA_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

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


class SecurityQuestionItem(BaseModel):
    question: str
    answer: str = Field(..., min_length=1, max_length=200)


class SendOtpRequest(BaseModel):
    email: EmailStr


class VerifyOtpAndRegisterRequest(BaseModel):
    email: EmailStr
    otp: str
    full_name: str = Field(..., min_length=1, max_length=50)
    password: str = Field(..., min_length=8)
    security_questions: list[SecurityQuestionItem] = Field(..., min_length=3, max_length=3)
    captcha_id: str
    captcha_answer: str


class VerifyResetOtpRequest(BaseModel):
    email: EmailStr
    otp: str


class ResetPasswordRequest(BaseModel):
    email: EmailStr
    otp: str
    new_password: str = Field(..., min_length=8)


class EmailOnlyRequest(BaseModel):
    email: EmailStr


class ResetPasswordWithQuestionsRequest(BaseModel):
    email: EmailStr
    answers: list[SecurityQuestionItem] = Field(..., min_length=3, max_length=3)
    new_password: str = Field(..., min_length=8)
    captcha_id: str
    captcha_answer: str


class LoginWithCaptchaIn(BaseModel):
    email: EmailStr
    password: str
    captcha_id: str
    captcha_answer: str


def _get_client_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else "unknown"


def _record_ip_failure(client_ip: str, now: float) -> None:
    timestamps = [t for t in IP_FAILURES.get(client_ip, []) if now - t < IP_WINDOW_SECONDS]
    timestamps.append(now)
    IP_FAILURES[client_ip] = timestamps
    if len(timestamps) >= IP_BLOCK_THRESHOLD:
        IP_BLOCKED_UNTIL[client_ip] = now + IP_WINDOW_SECONDS


def _verify_captcha_or_raise(captcha_id: str, captcha_answer: str) -> None:
    cid = (captcha_id or "").strip()
    ans = (captcha_answer or "").strip().upper()
    cached = CAPTCHA_CACHE.pop(cid, None)
    if not cached or time.time() > cached["expires_at"]:
        raise HTTPException(status_code=400, detail="CAPTCHA expired. Please refresh and try again.")
    if cached["code"] != ans:
        raise HTTPException(status_code=400, detail="Incorrect CAPTCHA code. Please try again.")


def _validate_and_hash_questions(items: list[SecurityQuestionItem]) -> list[dict]:
    if len(items) != 3:
        raise HTTPException(status_code=400, detail="Please select and answer exactly 3 security questions.")
    chosen = [item.question.strip() for item in items]
    if len(set(chosen)) != 3:
        raise HTTPException(status_code=400, detail="Please choose 3 different security questions.")
    for q in chosen:
        if q not in SECURITY_QUESTIONS_BANK:
            raise HTTPException(status_code=400, detail=f"Invalid security question: {q}")

    stored = []
    for item in items:
        ans_clean = item.answer.strip().lower()
        if not ans_clean:
            raise HTTPException(status_code=400, detail="All 3 security question answers are required.")
        stored.append({
            "question": item.question.strip(),
            "answer_hash": hash_password(ans_clean),
        })
    return stored


def send_otp_email(to_email: str, otp_code: str, purpose: str = "registration"):
    smtp_server = os.getenv("SMTP_SERVER", "smtp.gmail.com")
    smtp_port = int(os.getenv("SMTP_PORT", 587))
    smtp_user = os.getenv("SMTP_USER", "").strip()
    smtp_password = os.getenv("SMTP_PASSWORD", "").strip()

    if not smtp_user or not smtp_password:
        print(f"\n[BACKEND ERROR] SMTP_USER o SMTP_PASSWORD wala makit-i sa .env!")
        print(f"[TEST OTP] Code para sa {to_email}: {otp_code}\n")
        raise HTTPException(
            status_code=500,
            detail="Email service not configured. Please add SMTP_USER and SMTP_PASSWORD in .env",
        )

    is_reset = purpose == "reset"
    subject = (
        f"{otp_code} is your Venue Vendor Finder Password Reset Code"
        if is_reset
        else f"{otp_code} is your Venue Vendor Finder Verification Code"
    )
    intro_text = (
        "You requested a password reset. Please use the following 6-digit verification code to set a new password:"
        if is_reset
        else "Hello! Thank you for registering. Please use the following verification code to complete your account registration:"
    )

    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = f"Venue Vendor Finder <{smtp_user}>"
    msg["To"] = to_email

    html_content = f"""
    <div style="font-family: Arial, sans-serif; max-width: 520px; margin: 0 auto; padding: 24px; border: 1px solid #e0e0e0; border-radius: 12px; background-color: #ffffff;">
        <h2 style="color: #0B6E69; margin-top: 0;">Venue Vendor Finder</h2>
        <p style="color: #4b5563; font-size: 15px;">{intro_text}</p>
        <div style="text-align: center; margin: 30px 0;">
            <span style="font-size: 32px; font-weight: bold; letter-spacing: 6px; color: #0B6E69; background: #e6f4f2; padding: 12px 28px; border-radius: 8px; display: inline-block;">{otp_code}</span>
        </div>
        <p style="color: #6b7280; font-size: 13px;">This code will expire in <strong>10 minutes</strong>. If you didn't request this, please ignore this email.</p>
        <hr style="border: none; border-top: 1px solid #f3f4f6; margin: 20px 0;" />
        <p style="color: #9ca3af; font-size: 11px; text-align: center;">Region XIII &bull; Caraga Event Directory &bull; Automated System Email</p>
    </div>
    """
    msg.attach(MIMEText(html_content, "html"))

    with smtplib.SMTP(smtp_server, smtp_port, timeout=15) as server:
        server.starttls()
        server.login(smtp_user, smtp_password)
        server.send_message(msg)


# ==============================================================================
# CAPTCHA & SECURITY QUESTIONS BANK ENDPOINTS
# ==============================================================================
@router.get("/captcha")
def generate_captcha():
    code = "".join(random.choices(CAPTCHA_CHARS, k=6))
    captcha_id = uuid.uuid4().hex
    CAPTCHA_CACHE[captcha_id] = {
        "code": code,
        "expires_at": time.time() + CAPTCHA_EXPIRY_SECONDS,
    }
    return {
        "captcha_id": captcha_id,
        "challenge": code,
        "expires_in": CAPTCHA_EXPIRY_SECONDS,
    }


@router.get("/security-questions")
def get_security_questions_bank():
    return {
        "questions": SECURITY_QUESTIONS_BANK,
        "required_count": 3,
    }


# ==============================================================================
# REGISTRATION OTP ENDPOINTS
# ==============================================================================
@router.post("/send-otp")
def send_otp(data: SendOtpRequest, db: Session = Depends(get_db)):
    email_clean = data.email.strip().lower()

    existing = db.query(User).filter(User.email == email_clean).first()
    if existing:
        raise HTTPException(status_code=409, detail="Email is already registered")

    otp_code = f"{random.randint(100000, 999999)}"
    OTP_CACHE[email_clean] = {
        "code": otp_code,
        "expires_at": time.time() + OTP_EXPIRY_SECONDS,
    }

    send_otp_email(email_clean, otp_code, purpose="registration")
    return {"message": "OTP sent successfully to email", "email": email_clean}


@router.post("/verify-otp-and-register", response_model=UserOut, status_code=status.HTTP_201_CREATED)
def verify_otp_and_register(data: VerifyOtpAndRegisterRequest, db: Session = Depends(get_db)):
    _verify_captcha_or_raise(data.captcha_id, data.captcha_answer)
    hashed_questions = _validate_and_hash_questions(data.security_questions)

    email_clean = data.email.strip().lower()

    cached = OTP_CACHE.get(email_clean)
    if not cached:
        raise HTTPException(status_code=400, detail="No OTP requested or code expired. Please request again.")

    if time.time() > cached["expires_at"]:
        OTP_CACHE.pop(email_clean, None)
        raise HTTPException(status_code=400, detail="OTP has expired. Please request a new one.")

    if cached["code"] != data.otp.strip():
        raise HTTPException(status_code=400, detail="Invalid OTP code. Please check your email.")

    existing = db.query(User).filter(User.email == email_clean).first()
    if existing:
        raise HTTPException(status_code=409, detail="Email already registered")

    user = User(
        full_name=data.full_name.strip(),
        email=email_clean,
        hashed_password=hash_password(data.password),
        security_questions=hashed_questions,
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    OTP_CACHE.pop(email_clean, None)
    return user


# ==============================================================================
# FORGOT PASSWORD (OTP + SECURITY QUESTIONS)
# ==============================================================================
@router.post("/send-reset-otp")
def send_reset_otp(data: SendOtpRequest, db: Session = Depends(get_db)):
    email_clean = data.email.strip().lower()

    user = db.query(User).filter(User.email == email_clean).first()
    if not user:
        raise HTTPException(status_code=404, detail="No account found with that email address")

    otp_code = f"{random.randint(100000, 999999)}"
    OTP_CACHE[f"reset:{email_clean}"] = {
        "code": otp_code,
        "expires_at": time.time() + OTP_EXPIRY_SECONDS,
    }

    send_otp_email(email_clean, otp_code, purpose="reset")
    return {"message": "Password reset code sent to email", "email": email_clean}


@router.post("/verify-reset-otp")
def verify_reset_otp(data: VerifyResetOtpRequest):
    email_clean = data.email.strip().lower()
    cached = OTP_CACHE.get(f"reset:{email_clean}")

    if not cached:
        raise HTTPException(status_code=400, detail="No reset code requested or code expired.")

    if time.time() > cached["expires_at"]:
        OTP_CACHE.pop(f"reset:{email_clean}", None)
        raise HTTPException(status_code=400, detail="Reset code has expired. Please request a new one.")

    if cached["code"] != data.otp.strip():
        raise HTTPException(status_code=400, detail="Invalid verification code. Please check your email.")

    return {"message": "OTP verified"}


@router.post("/reset-password")
def reset_password(data: ResetPasswordRequest, db: Session = Depends(get_db)):
    email_clean = data.email.strip().lower()
    cached = OTP_CACHE.get(f"reset:{email_clean}")

    if not cached or time.time() > cached["expires_at"] or cached["code"] != data.otp.strip():
        raise HTTPException(status_code=400, detail="Invalid or expired reset code.")

    user = db.query(User).filter(User.email == email_clean).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    user.hashed_password = hash_password(data.new_password)
    db.commit()

    OTP_CACHE.pop(f"reset:{email_clean}", None)
    LOGIN_ATTEMPTS.pop(email_clean, None)
    return {"message": "Password updated successfully"}


@router.post("/user-security-questions")
def get_user_security_questions(data: EmailOnlyRequest, db: Session = Depends(get_db)):
    email_clean = data.email.strip().lower()
    user = db.query(User).filter(User.email == email_clean).first()
    if not user:
        raise HTTPException(status_code=404, detail="No account found with that email address")
    if not user.security_questions or len(user.security_questions) < 3:
        raise HTTPException(status_code=400, detail="This account has not set up 3 security questions yet.")
    return {
        "questions": [item["question"] for item in user.security_questions],
    }


@router.post("/reset-password-with-questions")
def reset_password_with_questions(data: ResetPasswordWithQuestionsRequest, db: Session = Depends(get_db)):
    _verify_captcha_or_raise(data.captcha_id, data.captcha_answer)

    email_clean = data.email.strip().lower()
    user = db.query(User).filter(User.email == email_clean).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if not user.security_questions or len(user.security_questions) < 3:
        raise HTTPException(status_code=400, detail="Security questions not configured for this account.")

    stored_map = {item["question"]: item["answer_hash"] for item in user.security_questions}
    for ans in data.answers:
        q = ans.question.strip()
        expected_hash = stored_map.get(q)
        if not expected_hash or not verify_password(ans.answer.strip().lower(), expected_hash):
            raise HTTPException(status_code=400, detail="One or more security answers are incorrect.")

    user.hashed_password = hash_password(data.new_password)
    db.commit()

    LOGIN_ATTEMPTS.pop(email_clean, None)
    return {"message": "Password updated successfully"}


# ==============================================================================
# AUTH ENDPOINTS (CAPTCHA + PER-EMAIL LOCKOUT + IP BLOCKING)
# ==============================================================================
@router.post("/register", response_model=UserOut, status_code=status.HTTP_201_CREATED)
def register(data: UserCreate, db: Session = Depends(get_db)):
    email_clean = data.email.strip().lower()
    existing = db.query(User).filter(User.email == email_clean).first()
    if existing:
        raise HTTPException(status_code=409, detail="Email already registered")

    user = User(
        full_name=data.full_name.strip()[:50],
        email=email_clean,
        hashed_password=hash_password(data.password),
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return user


@router.post("/login", response_model=Token)
def login(data: LoginWithCaptchaIn, request: Request, db: Session = Depends(get_db)):
    now = time.time()
    client_ip = _get_client_ip(request)

    # 1. Check IP block (10 failures in 10 minutes across any account)
    ip_blocked_until = IP_BLOCKED_UNTIL.get(client_ip, 0.0)
    if now < ip_blocked_until:
        remaining = int(ip_blocked_until - now) + 1
        mins, secs = divmod(remaining, 60)
        raise HTTPException(
            status_code=429,
            detail=f"IP temporarily blocked due to too many failed attempts. Try again in {mins}m {secs}s.",
        )

    # 2. Verify CAPTCHA
    _verify_captcha_or_raise(data.captcha_id, data.captcha_answer)

    # 3. Check per-email lockout
    email_clean = data.email.strip().lower()
    tracker = LOGIN_ATTEMPTS.get(email_clean, {"failures": 0, "locked_until": 0.0})

    if now < tracker["locked_until"]:
        remaining = int(tracker["locked_until"] - now) + 1
        raise HTTPException(
            status_code=429,
            detail=f"Too many failed log-ins. Try again in {remaining}s.",
        )

    user = db.query(User).filter(User.email == email_clean).first()
    if not user:
        _record_ip_failure(client_ip, now)
        if now < IP_BLOCKED_UNTIL.get(client_ip, 0.0):
            raise HTTPException(
                status_code=429,
                detail="Too many failed login attempts from this IP. Blocked for 10 minutes.",
            )
        raise HTTPException(
            status_code=404,
            detail="Account not registered. Please sign up first.",
        )

    if not verify_password(data.password, user.hashed_password):
        _record_ip_failure(client_ip, now)
        failures = tracker["failures"] + 1
        lock_seconds = 0
        if failures == 3:
            lock_seconds = 15
        elif failures == 6:
            lock_seconds = 30
        elif failures >= 9 and failures % 3 == 0:
            lock_seconds = 60

        LOGIN_ATTEMPTS[email_clean] = {
            "failures": failures,
            "locked_until": now + lock_seconds if lock_seconds > 0 else 0.0,
        }

        if now < IP_BLOCKED_UNTIL.get(client_ip, 0.0):
            raise HTTPException(
                status_code=429,
                detail="Too many failed login attempts from this IP. Blocked for 10 minutes.",
            )
        if lock_seconds > 0:
            raise HTTPException(
                status_code=429,
                detail=f"Too many failed log-ins. Try again in {lock_seconds}s.",
            )
        raise HTTPException(status_code=401, detail="Invalid email or password")

    # Reset failed attempts on successful login
    LOGIN_ATTEMPTS.pop(email_clean, None)

    return Token(
        access_token=create_access_token(user.id, user.role),
        full_name=user.full_name,
        email=user.email,
    )


# ==============================================================================
# AUTH DEPENDENCIES (CURRENT USER & ADMIN CHECK)
# ==============================================================================
def get_optional_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: Session = Depends(get_db),
) -> User | None:
    if credentials is None:
        return None
    try:
        payload = jwt.decode(credentials.credentials, SECRET_KEY, algorithms=[ALGORITHM])
    except jwt.PyJWTError:
        return None
    return db.query(User).filter(User.id == int(payload["sub"])).first()


def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: Session = Depends(get_db),
) -> User:
    if credentials is None:
        raise HTTPException(status_code=401, detail="Login required")
    try:
        payload = jwt.decode(credentials.credentials, SECRET_KEY, algorithms=[ALGORITHM])
    except jwt.PyJWTError:
        raise HTTPException(status_code=401, detail="Invalid or expired token")

    user = db.query(User).filter(User.id == int(payload["sub"])).first()
    if not user:
        raise HTTPException(status_code=401, detail="User not found")
    return user


def require_admin(current_user: User = Depends(get_current_user)) -> User:
    if (current_user.role or "").lower() != "admin":
        raise HTTPException(status_code=403, detail="Admin access required")
    return current_user


@router.get("/me", response_model=UserOut)
def me(current_user: User = Depends(get_current_user)):
    return current_user