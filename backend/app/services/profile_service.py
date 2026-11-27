import logging
from datetime import datetime, timezone
from typing import Any, Dict, Optional
from app.core.supabase_client import (
    get_supabase_admin_client,
    get_supabase_client,
    is_supabase_configured,
)
from app.schemas.profile import ProfileResponse

logger = logging.getLogger(__name__)

# In-memory store for fallback/testing when Supabase remote is offline, mocked, or initializing
_mock_profiles_db: Dict[str, Dict[str, Any]] = {}


def _get_active_client():
    """Prefers admin client with elevated service role privileges, falling back to anon client."""
    try:
        return get_supabase_admin_client()
    except Exception:
        return get_supabase_client()


def get_or_create_profile(
    user_id: str,
    email: str,
    full_name: Optional[str] = None,
    user_metadata: Optional[Dict[str, Any]] = None,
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

    if is_supabase_configured():
        try:
            supabase = _get_active_client()
            response = supabase.table("profiles").select("*").eq("id", user_id).execute()
            rows = response.data or []

            if rows:
                data = rows[0]
                return ProfileResponse(
                    id=str(data["id"]),
                    full_name=data.get("full_name") or resolved_name,
                    email=data.get("email") or email,
                    phone=data.get("phone"),
                    avatar_url=data.get("avatar_url"),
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
            insert_resp = supabase.table("profiles").insert(new_profile).execute()
            inserted_data = (insert_resp.data or [new_profile])[0]
            return ProfileResponse(**inserted_data)
        except Exception as exc:
            logger.warning(f"Error querying public.profiles in Supabase: {exc}. Using fallback.")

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

    return ProfileResponse(**_mock_profiles_db[user_id])


def update_profile(
    user_id: str,
    update_data: Dict[str, Any],
) -> ProfileResponse:
    """Updates selected fields in public.profiles."""
    clean_data = {k: v for k, v in update_data.items() if v is not None}

    if is_supabase_configured():
        try:
            supabase = _get_active_client()
            resp = supabase.table("profiles").update(clean_data).eq("id", user_id).execute()
            if resp.data:
                return ProfileResponse(**resp.data[0])
        except Exception as exc:
            logger.warning(f"Error updating public.profiles in Supabase: {exc}. Using fallback.")

    # Fallback update
    profile = _mock_profiles_db.get(user_id, {
        "id": user_id,
        "full_name": "User",
        "email": "user@example.com",
    })
    profile.update(clean_data)
    _mock_profiles_db[user_id] = profile
    return ProfileResponse(**profile)
