import logging
from fastapi import HTTPException
from datetime import datetime, timezone
from typing import Any, Dict, Optional
from app.core.supabase_client import (
    get_supabase_admin_client,
    is_supabase_configured,
)
from app.schemas.profile import ProfileResponse

logger = logging.getLogger(__name__)

# In-memory store for explicitly unconfigured development and testing.
_mock_profiles_db: Dict[str, Dict[str, Any]] = {}

# Supabase Auth manages this server-only field. An empty string records removal
# and prevents an older profile row or OAuth picture from resurfacing.
AVATAR_METADATA_KEY = "summarize_ai_avatar_url"
LEGACY_STOCK_AVATAR = "https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150"


def get_or_create_profile(
    user_id: str,
    email: str,
    full_name: Optional[str] = None,
    user_metadata: Optional[Dict[str, Any]] = None,
    app_metadata: Optional[Dict[str, Any]] = None,
) -> ProfileResponse:
    """
    Fetches the profile for the given user_id from public.profiles,
    or creates an initial record if one does not exist yet.
    """
    resolved_name = (
        full_name
        or (user_metadata.get("full_name") if user_metadata else None)
        or (user_metadata.get("name") if user_metadata else None)
        or email.split("@")[0].capitalize()
    )

    def resolved_avatar(legacy_url=None):
        if app_metadata is not None and AVATAR_METADATA_KEY in app_metadata:
            return app_metadata[AVATAR_METADATA_KEY] or None
        if legacy_url and legacy_url != LEGACY_STOCK_AVATAR and legacy_url.startswith(("https://", "http://", "data:image/")):
            return legacy_url
        oauth_url = (user_metadata or {}).get("avatar_url") or (user_metadata or {}).get("picture")
        return oauth_url if isinstance(oauth_url, str) and oauth_url.startswith("https://") else None

    if is_supabase_configured():
        try:
            supabase = get_supabase_admin_client()
            response = supabase.table("profiles").select("*").eq("id", user_id).execute()
            rows = response.data or []

            if rows:
                data = rows[0]
                return ProfileResponse(
                    id=str(data["id"]),
                    full_name=data.get("full_name") or resolved_name,
                    email=data.get("email") or email,
                    phone=data.get("phone"),
                    avatar_url=resolved_avatar(data.get("avatar_url")),
                    profile_type=data.get("profile_type") or "student",
                    experience_mode=data.get("experience_mode") or "study",
                    theme_mode=data.get("theme_mode") or "light",
                    summary_length=data.get("summary_length") or "medium",
                    notifications_enabled=data.get("notifications_enabled", True),
                    created_at=str(data.get("created_at") or datetime.now(timezone.utc).isoformat()),
                )

            # Insert new profile row
            new_profile = {
                "id": user_id,
                "full_name": resolved_name,
                "email": email,
                "profile_type": "student",
                "experience_mode": "study",
                "theme_mode": "light",
                "summary_length": "medium",
                "notifications_enabled": True,
                "created_at": datetime.now(timezone.utc).isoformat(),
            }
            insert_resp = supabase.table("profiles").upsert(
                new_profile, on_conflict="id", ignore_duplicates=True,
            ).execute()
            if not insert_resp.data:
                # Another request or the auth trigger created the row first.
                insert_resp = supabase.table("profiles").select("*").eq("id", user_id).execute()
            inserted_data = insert_resp.data[0]
            return ProfileResponse(**(inserted_data | {"avatar_url": resolved_avatar()}))
        except Exception as exc:
            logger.warning("Profile storage read failed (%s).", getattr(exc, "code", type(exc).__name__))
            raise HTTPException(503, "Profile storage is temporarily unavailable. Please try again.") from exc

    # Fallback in-memory profile
    if user_id not in _mock_profiles_db:
        _mock_profiles_db[user_id] = {
            "id": user_id,
            "full_name": resolved_name,
            "email": email,
            "phone": None,
            "avatar_url": None,
            "profile_type": "student",
            "experience_mode": "study",
            "theme_mode": "light",
            "summary_length": "medium",
            "notifications_enabled": True,
            "created_at": datetime.now(timezone.utc).isoformat(),
        }

    return ProfileResponse(**(_mock_profiles_db[user_id] | {"avatar_url": resolved_avatar()}))


def update_profile(
    user_id: str,
    update_data: Dict[str, Any],
) -> ProfileResponse:
    """Updates selected fields in public.profiles."""
    clean_data = {k: v for k, v in update_data.items() if v is not None}

    if is_supabase_configured():
        try:
            supabase = get_supabase_admin_client()
            resp = supabase.table("profiles").update(clean_data).eq("id", user_id).execute()
            if resp.data:
                return ProfileResponse(**resp.data[0])
            raise HTTPException(404, "Your profile is no longer available. Sign in again.")
        except HTTPException:
            raise
        except Exception as exc:
            logger.warning("Profile storage update failed (%s).", getattr(exc, "code", type(exc).__name__))
            raise HTTPException(503, "Profile storage is temporarily unavailable. Please try again.") from exc

    # Fallback update
    profile = _mock_profiles_db.get(user_id, {
        "id": user_id,
        "full_name": "User",
        "email": "user@example.com",
    })
    profile.update(clean_data)
    _mock_profiles_db[user_id] = profile
    return ProfileResponse(**profile)
