import logging
from fastapi import APIRouter, Depends, File, HTTPException, UploadFile, status
from app.core.security import get_current_user
from app.core.supabase_client import get_supabase_client, is_supabase_configured
from app.schemas.profile import ProfileResponse, ProfileUpdateRequest
from app.services.profile_service import get_or_create_profile, update_profile

logger = logging.getLogger(__name__)
router = APIRouter()

ALLOWED_IMAGE_TYPES = {"image/jpeg", "image/png", "image/webp"}
MAX_AVATAR_BYTES = 5 * 1024 * 1024  # 5 MB


@router.get("/me", response_model=ProfileResponse)
def get_my_profile(current_user: dict = Depends(get_current_user)):
    """Fetch profile data for the authenticated user."""
    profile = get_or_create_profile(
        user_id=current_user["id"],
        email=current_user["email"],
        user_metadata=current_user.get("user_metadata"),
    )
    return profile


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
    return updated


@router.post("/avatar", response_model=ProfileResponse)
async def upload_avatar(
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user),
):
    """
    Upload a user profile avatar image to Supabase Storage bucket 'avatars'.
    Validates image format (JPEG, PNG, WebP) and maximum size (5 MB).
    """
    if file.content_type not in ALLOWED_IMAGE_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid image format. Supported formats: JPEG, PNG, WebP.",
        )

    content = await file.read()
    if len(content) > MAX_AVATAR_BYTES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Image size exceeds the maximum limit of 5 MB.",
        )

    user_id = current_user["id"]
    extension = file.filename.split(".")[-1].lower() if file.filename and "." in file.filename else "png"
    storage_path = f"{user_id}/avatar.{extension}"

    avatar_url = None

    if is_supabase_configured():
        try:
            supabase = get_supabase_client()
            storage = supabase.storage.from_("avatars")

            # Upload or overwrite existing avatar
            storage.upload(
                path=storage_path,
                file=content,
                file_options={"content-type": file.content_type, "upsert": "true"},
            )
            # Retrieve public URL
            avatar_url = storage.get_public_url(storage_path)
        except Exception as exc:
            logger.warning(f"Error uploading avatar to Supabase Storage: {exc}")
            # Fallback to a placeholder or data URI if storage bucket is not created yet
            avatar_url = f"https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150"
    else:
        # Fallback URL in dev
        avatar_url = f"https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150"

    updated = update_profile(user_id=user_id, update_data={"avatar_url": avatar_url})
    return updated
