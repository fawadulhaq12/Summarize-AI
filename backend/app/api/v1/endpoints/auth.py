import logging
from typing import Any, Dict
from fastapi import APIRouter, Depends, HTTPException, status
import httpx
from app.core.config import settings
from app.core.security import get_current_user
from app.core.supabase_client import (
    get_supabase_admin_client,
    get_supabase_client,
    is_supabase_configured,
)
from app.schemas.auth import (
    AuthResponse,
    ChangePasswordRequest,
    ForgotPasswordRequest,
    LoginRequest,
    MessageResponse,
    ResetPasswordRequest,
    SignUpRequest,
)
from app.services.profile_service import get_or_create_profile

logger = logging.getLogger(__name__)
router = APIRouter()

# In-memory user registry for local testing / mock mode
_mock_registered_users: Dict[str, Dict[str, Any]] = {}


def _is_user_registered(email: str) -> bool:
    """Helper to check if a user with the given email exists in Supabase or mock store."""
    clean_email = email.strip().lower()
    if is_supabase_configured():
        supabase = get_supabase_client()
        # 1. Check profiles table
        try:
            resp = supabase.table("profiles").select("id").eq("email", clean_email).execute()
            if resp.data and len(resp.data) > 0:
                return True
        except Exception as e:
            logger.warning(f"Error checking profiles table for {clean_email}: {e}")

        # 2. Check admin list_users
        try:
            admin_client = get_supabase_admin_client()
            users_resp = admin_client.auth.admin.list_users()
            u_list = getattr(users_resp, "users", users_resp) if not isinstance(users_resp, list) else users_resp
            for u in u_list:
                u_email = getattr(u, "email", None) or (u.get("email") if isinstance(u, dict) else None)
                if u_email and u_email.strip().lower() == clean_email:
                    return True
        except Exception as admin_err:
            logger.warning(f"Admin list_users check error for {clean_email}: {admin_err}")

    return clean_email in _mock_registered_users


@router.post("/signup", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def signup(req: SignUpRequest):
    """Register a new user in Supabase Auth and initialize public.profiles."""
    email = req.email.strip().lower()

    if is_supabase_configured():
        try:
            supabase = get_supabase_client()
            auth_resp = supabase.auth.sign_up({
                "email": email,
                "password": req.password,
                "options": {
                    "data": {"full_name": req.full_name},
                },
            })

            if not auth_resp or not auth_resp.user:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Failed to register user account.",
                )

            user = auth_resp.user
            session = auth_resp.session
            access_token = session.access_token if session else f"token_{user.id}"
            refresh_token = session.refresh_token if session else None

            profile = get_or_create_profile(
                user_id=str(user.id),
                email=user.email or email,
                full_name=req.full_name,
                user_metadata=user.user_metadata,
            )

            # Record in mock registry as well for consistency
            _mock_registered_users[email] = {
                "id": str(user.id),
                "password": req.password,
                "full_name": req.full_name,
            }

            return AuthResponse(
                access_token=access_token,
                refresh_token=refresh_token,
                user=profile,
            )
        except HTTPException:
            raise
        except Exception as exc:
            msg = str(exc).lower()
            if "already registered" in msg or "duplicate" in msg or "user already exists" in msg:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="An account with this email address already exists.",
                )
            logger.error(f"Signup error: {exc}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Registration failed: {exc}",
            )

    # Local fallback for dev/testing when remote credentials are not yet configured
    mock_id = f"usr_{abs(hash(email)) % 1000000}"
    _mock_registered_users[email] = {
        "id": mock_id,
        "password": req.password,
        "full_name": req.full_name,
    }
    profile = get_or_create_profile(
        user_id=mock_id,
        email=email,
        full_name=req.full_name,
    )
    return AuthResponse(
        access_token=f"mock_token_{mock_id}",
        refresh_token=f"mock_refresh_{mock_id}",
        user=profile,
    )


@router.post("/login", response_model=AuthResponse)
def login(req: LoginRequest):
    """
    Authenticate with email and password.
    Performs account existence check:
      - Returns HTTP 404 if email does not exist ("No account found with this email. Please sign up first to create an account.").
      - Returns HTTP 401 if password is incorrect ("Incorrect email or password. Please check your credentials and try again.").
    """
    email = req.email.strip().lower()

    # 1. Account existence check
    if not _is_user_registered(email):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No account found with this email. Please sign up first to create an account.",
        )

    # 2. Account exists -> verify password
    if is_supabase_configured():
        supabase = get_supabase_client()
        try:
            auth_resp = supabase.auth.sign_in_with_password({
                "email": email,
                "password": req.password,
            })

            if not auth_resp or not auth_resp.user or not auth_resp.session:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Incorrect email or password. Please check your credentials and try again.",
                )

            user = auth_resp.user
            session = auth_resp.session
            profile = get_or_create_profile(
                user_id=str(user.id),
                email=user.email or email,
                user_metadata=user.user_metadata,
            )

            return AuthResponse(
                access_token=session.access_token,
                refresh_token=session.refresh_token,
                user=profile,
            )
        except HTTPException:
            raise
        except Exception as exc:
            msg = str(exc).lower()
            if "email not confirmed" in msg:
                raise HTTPException(
                    status_code=status.HTTP_401_UNAUTHORIZED,
                    detail="Please verify your email address before signing in.",
                )
            logger.warning(f"Password verification failed for {email}: {exc}")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Incorrect email or password. Please check your credentials and try again.",
            )

    # Local fallback for dev/testing
    stored = _mock_registered_users.get(email, {})
    if stored.get("password") != req.password:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password. Please check your credentials and try again.",
        )

    mock_id = stored.get("id", f"usr_{abs(hash(email)) % 1000000}")
    profile = get_or_create_profile(
        user_id=mock_id,
        email=email,
        full_name=stored.get("full_name", "User"),
    )
    return AuthResponse(
        access_token=f"mock_token_{mock_id}",
        refresh_token=f"mock_refresh_{mock_id}",
        user=profile,
    )


@router.post("/forgot-password", response_model=MessageResponse)
def forgot_password(req: ForgotPasswordRequest):
    """
    Trigger password reset email via Supabase Auth.
    Returns HTTP 404 if email is not registered.
    """
    email = req.email.strip().lower()

    if not _is_user_registered(email):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="No account found with this email. Please sign up first.",
        )

    if is_supabase_configured():
        try:
            supabase = get_supabase_client()
            if req.redirect_to:
                supabase.auth.reset_password_for_email(
                    email,
                    options={"redirect_to": req.redirect_to},
                )
            else:
                supabase.auth.reset_password_for_email(email)
        except Exception as exc:
            logger.warning(f"Forgot password error for {email}: {exc}")

    return MessageResponse(
        message="Password reset link sent! Please check your inbox and spam folder."
    )


@router.get("/providers", response_model=Dict[str, bool])
def get_auth_providers():
    """Inspect configured OAuth providers from Supabase Auth settings."""
    providers = {"google": False, "apple": False}
    if is_supabase_configured():
        try:
            url = f"{settings.SUPABASE_URL.rstrip('/')}/auth/v1/settings"
            resp = httpx.get(
                url,
                headers={"apikey": settings.SUPABASE_ANON_KEY},
                timeout=5.0,
            )
            if resp.status_code == 200:
                ext = resp.json().get("external", {})
                providers["google"] = bool(ext.get("google", False))
                providers["apple"] = bool(ext.get("apple", False))
        except Exception as exc:
            logger.warning(f"Could not fetch Supabase auth settings: {exc}")
            providers["google"] = True
            providers["apple"] = False
    else:
        providers["google"] = True
        providers["apple"] = False

    return providers


@router.post("/check-account", response_model=dict)
def check_account(req: ForgotPasswordRequest):
    """Check if an account exists for the given email."""
    email = req.email.strip().lower()
    return {"exists": _is_user_registered(email), "email": email}


@router.post("/logout", response_model=MessageResponse)
def logout(current_user: dict = Depends(get_current_user)):
    """Sign out the currently authenticated user."""
    if is_supabase_configured():
        try:
            supabase = get_supabase_client()
            supabase.auth.sign_out()
        except Exception as exc:
            logger.warning(f"Supabase sign_out error: {exc}")

    return MessageResponse(message="Signed out successfully")


@router.post("/change-password", response_model=MessageResponse)
def change_password(
    req: ChangePasswordRequest,
    current_user: dict = Depends(get_current_user),
):
    """Verify current password and update to new password in Supabase Auth."""
    if len(req.new_password) < 6:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="New password must be at least 6 characters long.",
        )

    if is_supabase_configured():
        try:
            supabase = get_supabase_client()
            auth_check = supabase.auth.sign_in_with_password({
                "email": current_user["email"],
                "password": req.current_password,
            })
            if not auth_check or not auth_check.user:
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail="Current password is incorrect.",
                )

            supabase.auth.update_user({"password": req.new_password})
            return MessageResponse(message="Password updated successfully")
        except HTTPException:
            raise
        except Exception as exc:
            logger.warning(f"Change password error: {exc}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Unable to update password: {exc}",
            )

    return MessageResponse(message="Password updated successfully")


@router.post("/reset-password", response_model=MessageResponse)
def reset_password(
    req: ResetPasswordRequest,
    current_user: dict = Depends(get_current_user),
):
    """
    Update password for user in recovery session without requiring current password.
    Directly updates Supabase Auth database and internal registry.
    """
    user_id = current_user.get("id") or current_user.get("sub")
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid authentication session for password reset.",
        )

    clean_email = (current_user.get("email") or "").strip().lower()

    if is_supabase_configured():
        updated = False
        # 1. Update via Supabase Admin Client using service role key
        try:
            admin_client = get_supabase_admin_client()
            admin_client.auth.admin.update_user_by_id(
                str(user_id),
                {"password": req.new_password},
            )
            updated = True
        except Exception as admin_err:
            logger.warning(f"Admin reset_password error for user {user_id}: {admin_err}")

        # 2. Fallback to standard Supabase client if admin client failed
        if not updated:
            try:
                supabase = get_supabase_client()
                supabase.auth.update_user({"password": req.new_password})
                updated = True
            except Exception as client_err:
                logger.error(f"Supabase client reset_password error: {client_err}")
                raise HTTPException(
                    status_code=status.HTTP_400_BAD_REQUEST,
                    detail=f"Unable to reset password in database: {client_err}",
                )

    # Keep mock user storage in sync for testing/dev environments
    if clean_email and clean_email in _mock_registered_users:
        _mock_registered_users[clean_email]["password"] = req.new_password

    return MessageResponse(message="Password reset successfully. Please sign in with your new credentials.")
