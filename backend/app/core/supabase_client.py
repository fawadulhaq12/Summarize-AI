import logging
from functools import lru_cache
from typing import Optional
from supabase import Client, create_client
from app.core.config import settings

logger = logging.getLogger(__name__)


def is_supabase_configured() -> bool:
    """Check if Supabase credentials are validly defined and not default placeholders."""
    url = (settings.SUPABASE_URL or "").strip()
    key = (settings.SUPABASE_ANON_KEY or "").strip()

    if not url or not key:
        return False
    if "your_supabase" in url.lower() or "your_supabase" in key.lower():
        return False
    return True


@lru_cache()
def get_supabase_client() -> Client:
    """
    Returns a cached instance of the Supabase Client initialized with the anon key.
    Raises ValueError with a helpful message if credentials are not configured yet.
    """
    if not is_supabase_configured():
        raise ValueError(
            "Supabase client cannot be initialized: SUPABASE_URL and SUPABASE_ANON_KEY "
            "must be properly set in the backend .env file."
        )

    return create_client(settings.SUPABASE_URL, settings.SUPABASE_ANON_KEY)


@lru_cache()
def get_supabase_admin_client() -> Client:
    """
    Returns a cached instance of the Supabase Client initialized with the service role key.
    Use with care for elevated administrative database and auth operations.
    """
    url = (settings.SUPABASE_URL or "").strip()
    service_key = (settings.SUPABASE_SERVICE_ROLE_KEY or "").strip()

    if not url or not service_key or "your_supabase" in service_key.lower():
        raise ValueError(
            "Supabase admin client cannot be initialized: SUPABASE_SERVICE_ROLE_KEY "
            "must be properly set in the backend .env file."
        )

    return create_client(url, service_key)
