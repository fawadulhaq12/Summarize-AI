import hmac
from datetime import datetime, timedelta
from uuid import UUID

from app.core.config import settings
from app.services.study_material import fail


def _signature(plan_id: str, session_id: str, claims: str, purpose: str = "progress") -> str:
    # Domain-separate these write-only grants from both Supabase and application JWTs.
    secret = settings.SUPABASE_SERVICE_ROLE_KEY.strip()
    if not secret:
        fail("Notification progress is temporarily unavailable.", 503)
    key = hmac.digest(secret.encode(), f"summarizeai/study-notification-{purpose}/v1".encode(), "sha256")
    return hmac.digest(key, f"{plan_id}:{session_id}:{claims}".encode(), "sha256").hex()


def issue(user_id: str, plan_id: str, session_id: str, at: str, expires_at: str, *, purpose: str = "progress") -> str:
    # Keep an upload grace period for work performed offline before the local deadline.
    due = int(datetime.fromisoformat(at).timestamp())
    expires = int((datetime.fromisoformat(expires_at) + timedelta(days=7)).timestamp())
    claims = f"{user_id}.{due}.{expires}"
    return f"{claims}.{_signature(plan_id, session_id, claims, purpose)}"


def verify(token: str, plan_id: UUID, session_id: UUID, now: datetime, *, purpose: str = "progress") -> tuple[str, int]:
    try:
        user_id, due, expires, signature = token.split(".") if len(token) < 160 else ()
        if str(UUID(user_id)) != user_id or not due.isascii() or not expires.isascii():
            raise ValueError
        if not due.isdecimal() or not expires.isdecimal() or len(signature) != 64:
            raise ValueError
        if not signature.isascii() or now.timestamp() >= int(expires):
            raise ValueError
        claims = f"{user_id}.{due}.{expires}"
        if not hmac.compare_digest(signature, _signature(str(plan_id), str(session_id), claims, purpose)):
            raise ValueError
        if now.timestamp() < int(due):
            if purpose == "delivery-android":
                fail("The scheduled notification is not due yet. Retry at its scheduled time.", 425)
            raise ValueError
    except ValueError:
        fail("This notification progress grant is invalid or expired.", 401)
    return user_id, int(due)
