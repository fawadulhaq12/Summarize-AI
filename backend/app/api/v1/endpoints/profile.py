import logging
from urllib.parse import urlsplit
from uuid import uuid4
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from app.core.security import get_current_user
from app.core.config import settings
from app.core.supabase_client import get_supabase_admin_client, get_supabase_client, is_supabase_configured
from app.schemas.profile import ProfileResponse, ProfileUpdateRequest
from app.services.profile_service import AVATAR_METADATA_KEY, LEGACY_STOCK_AVATAR, get_or_create_profile, update_profile

logger = logging.getLogger(__name__)
router = APIRouter()

MAX_AVATAR_BYTES = 5 * 1024 * 1024  # 5 MB
PRESET_AVATARS = {
    LEGACY_STOCK_AVATAR,
    "https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=150",
    "https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150",
    "https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150",
}


def _profile_for(user, app_metadata):
    return get_or_create_profile(
        user_id=user["id"], email=user["email"],
        user_metadata=user.get("user_metadata"), app_metadata=app_metadata,
    )


def _avatar_service_error(exc):
    logger.warning("Profile photo operation failed (%s).", getattr(exc, "code", type(exc).__name__))
    return HTTPException(status_code=503, detail="Profile photos are temporarily unavailable. Please try again.")


def _remove_object(storage, path):
    try:
        storage.remove([path])
    except Exception as exc:
        logger.warning("Could not remove superseded profile photo (%s).", type(exc).__name__)


def _persist_avatar(client, storage, current_user, previous_url, url):
    user_id = current_user["id"]
    client.auth.admin.update_user_by_id(user_id, {"app_metadata": {AVATAR_METADATA_KEY: url}})
    if previous_url:
        previous = urlsplit(previous_url)
        prefix = f"/storage/v1/object/public/avatars/{user_id}/"
        if previous.netloc == urlsplit(settings.SUPABASE_URL).netloc and previous.path.startswith(prefix):
            filename = previous.path.removeprefix(prefix)
            if filename and "/" not in filename and filename not in {".", ".."}:
                _remove_object(storage, f"{user_id}/{filename}")


@router.get("/me", response_model=ProfileResponse)
def get_my_profile(current_user: dict = Depends(get_current_user)):
    """Fetch profile data for the authenticated user."""
    app_metadata = current_user.get("app_metadata")
    if is_supabase_configured() and settings.SUPABASE_SERVICE_ROLE_KEY:
        try:
            account = get_supabase_admin_client().auth.admin.get_user_by_id(current_user["id"]).user
            app_metadata = account.app_metadata
        except Exception as exc:
            raise _avatar_service_error(exc) from exc
    return _profile_for(current_user, app_metadata)


@router.patch("/me", response_model=ProfileResponse)
def update_my_profile(
    req: ProfileUpdateRequest,
    current_user: dict = Depends(get_current_user),
):
    """
    Update profile fields (full name, phone, preferences, experience mode, theme).
    If email is modified, update in Supabase Auth as well.
    """
    user_id = current_user["id"]
    payload = req.model_dump(exclude_unset=True)
    if "avatar_url" in payload:
        avatar_url = payload.pop("avatar_url") or ""
        if avatar_url and avatar_url not in PRESET_AVATARS:
            raise HTTPException(status_code=400, detail="Upload an image or choose a preset photo.")
        if not is_supabase_configured():
            raise HTTPException(status_code=503, detail="Profile photo storage is unavailable.")
        profile = get_my_profile(current_user)
        try:
            client = get_supabase_admin_client()
            _persist_avatar(client, client.storage.from_("avatars"), current_user, profile.avatar_url, avatar_url)
        except Exception as exc:
            raise _avatar_service_error(exc) from exc
        if not payload:
            return profile.model_copy(update={"avatar_url": avatar_url or None})
    else:
        avatar_url = None

    if req.email and req.email != current_user["email"] and is_supabase_configured():
        try:
            supabase = get_supabase_client()
            supabase.auth.update_user({"email": str(req.email)})
        except Exception as exc:
            logger.warning(f"Failed to update email in Supabase Auth: {exc}")
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=f"Failed to update email address: {exc}",
            )

    updated = update_profile(user_id=user_id, update_data=payload)
    if avatar_url is not None:
        return updated.model_copy(update={"avatar_url": avatar_url or None})
    return updated.model_copy(update={"avatar_url": get_my_profile(current_user).avatar_url})


@router.post("/avatar", response_model=ProfileResponse)
def upload_avatar(
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user),
):
    """
    Upload a user profile avatar image to Supabase Storage bucket 'avatars'.
    Validates image format (JPEG, PNG, WebP) and maximum size (5 MB).
    """
    content = file.file.read(MAX_AVATAR_BYTES + 1)
    if len(content) > MAX_AVATAR_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Image size exceeds the maximum limit of 5 MB.",
        )

    if content.startswith(b"\x89PNG\r\n\x1a\n"):
        extension, content_type = "png", "image/png"
    elif content.startswith(b"\xff\xd8\xff"):
        extension, content_type = "jpg", "image/jpeg"
    elif content.startswith(b"RIFF") and content[8:12] == b"WEBP":
        extension, content_type = "webp", "image/webp"
    else:
        raise HTTPException(status_code=400, detail="Choose a valid JPEG, PNG, or WebP image.")

    if not is_supabase_configured():
        raise HTTPException(status_code=503, detail="Profile photo storage is unavailable.")

    profile = get_my_profile(current_user)
    # Each revision has its own URL so both Flutter and browser caches refresh.
    storage_path = f"{current_user['id']}/{uuid4().hex}.{extension}"
    try:
        client = get_supabase_admin_client()
        storage = client.storage.from_("avatars")
        storage.upload(path=storage_path, file=content, file_options={"content-type": content_type})
        try:
            avatar_url = storage.get_public_url(storage_path).rstrip("?")
            _persist_avatar(client, storage, current_user, profile.avatar_url, avatar_url)
        except Exception:
            _remove_object(storage, storage_path)
            raise
    except Exception as exc:
        raise _avatar_service_error(exc) from exc
    return profile.model_copy(update={"avatar_url": avatar_url})
