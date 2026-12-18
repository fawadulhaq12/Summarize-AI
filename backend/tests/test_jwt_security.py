import time
import uuid
import jwt
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from app.api.v1.endpoints import study_plans
from app.core.config import settings
from app.core.security import verify_token
from app.main import app

TEST_SECRET = "test-secret-key-for-unit-testing-32-chars-long!"
TEST_USER_ID = str(uuid.uuid4())


@pytest.fixture(autouse=True)
def configure_test_secret(monkeypatch):
    """Ensure test secret is configured for symmetric testing."""
    monkeypatch.setattr(settings, "SUPABASE_JWT_SECRET", TEST_SECRET)
    monkeypatch.setattr(settings, "SUPABASE_URL", "https://testproject.supabase.co")


def create_token(
    sub: str = TEST_USER_ID,
    exp_delta: int = 3600,
    aud: str = "authenticated",
    iss: str = "https://testproject.supabase.co/auth/v1",
    secret: str = TEST_SECRET,
    alg: str = "HS256",
    extra_headers: dict = None,
):
    headers = {"alg": alg, "typ": "JWT"}
    if extra_headers:
        headers.update(extra_headers)
    payload = {
        "sub": sub,
        "aud": aud,
        "iss": iss,
        "exp": int(time.time()) + exp_delta,
        "email": "user@example.com",
    }
    return jwt.encode(payload, secret, algorithm=alg, headers=headers)


def test_valid_token_verification():
    """Valid token should decode and return correct payload with sub."""
    token = create_token()
    payload = verify_token(token)
    assert payload["sub"] == TEST_USER_ID
    assert payload["email"] == "user@example.com"
    assert payload["aud"] == "authenticated"


def test_expired_token_rejected(monkeypatch):
    """Expired token must raise 401."""
    token = create_token(exp_delta=-60)  # Expired 60s ago
    with pytest.raises(HTTPException) as exc_info:
        verify_token(token)
    assert exc_info.value.status_code == 401
    assert "expired" in exc_info.value.detail.lower()

    def unexpected_storage_call():
        pytest.fail("An expired token reached Study Planner storage")

    monkeypatch.setattr(study_plans, "get_supabase_admin_client", unexpected_storage_call)
    response = TestClient(app).get(
        "/api/v1/study-plans/events",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert response.status_code == 401


def test_invalid_signature_rejected():
    """Token signed with wrong secret must raise 401."""
    token = create_token(secret="wrong-secret-key-12345678901234567890!")
    with pytest.raises(HTTPException) as exc_info:
        verify_token(token)
    assert exc_info.value.status_code == 401
    assert "invalid" in exc_info.value.detail.lower() or "signature" in exc_info.value.detail.lower()


def test_malformed_token_rejected():
    """Malformed non-JWT string must raise 401."""
    with pytest.raises(HTTPException) as exc_info:
        verify_token("not.a.valid.jwt.token")
    assert exc_info.value.status_code == 401


def test_unsupported_algorithm_rejected():
    """Algorithm 'none' or other unsupported algorithms must raise 401."""
    # Algorithm 'none'
    payload = {"sub": TEST_USER_ID, "aud": "authenticated", "exp": int(time.time()) + 3600}
    token = jwt.encode(payload, key="", algorithm="none")
    with pytest.raises(HTTPException) as exc_info:
        verify_token(token)
    assert exc_info.value.status_code == 401
    assert "unsupported" in exc_info.value.detail.lower()


def test_invalid_audience_rejected():
    """Token with wrong audience must raise 401."""
    token = create_token(aud="wrong_audience")
    with pytest.raises(HTTPException) as exc_info:
        verify_token(token)
    assert exc_info.value.status_code == 401
    assert "audience" in exc_info.value.detail.lower()


def test_missing_or_invalid_sub_uuid_rejected():
    """Token with missing or non-UUID sub must raise 401."""
    # Non-UUID string
    token = create_token(sub="invalid-non-uuid-string")
    with pytest.raises(HTTPException) as exc_info:
        verify_token(token)
    assert exc_info.value.status_code == 401
    assert "identifier" in exc_info.value.detail.lower() or "sub" in exc_info.value.detail.lower()
