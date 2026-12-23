import io
import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from app.core.security import get_current_user
from app.main import app
from app.services import profile_service

client = TestClient(app)

MOCK_USER = {
    "id": "test-user-123",
    "email": "testuser@example.com",
    "user_metadata": {"full_name": "Test User"},
    "token": "mock-token-abc",
}


def override_get_current_user():
    return MOCK_USER


def test_configured_profile_storage_failure_is_not_reported_as_success(monkeypatch):
    monkeypatch.setattr(profile_service, "is_supabase_configured", lambda: True)

    def denied():
        raise RuntimeError("storage access denied")

    monkeypatch.setattr(profile_service, "get_supabase_admin_client", denied)
    with pytest.raises(HTTPException) as read_error:
        profile_service.get_or_create_profile(MOCK_USER["id"], MOCK_USER["email"])
    assert read_error.value.status_code == 503
    with pytest.raises(HTTPException) as write_error:
        profile_service.update_profile(MOCK_USER["id"], {"theme_mode": "dark"})
    assert write_error.value.status_code == 503


def test_profile_initialization_keeps_row_created_by_concurrent_request(monkeypatch):
    from types import SimpleNamespace

    existing = {"id": MOCK_USER["id"], "email": MOCK_USER["email"], "full_name": "Saved name"}

    class Table:
        response = None
        reads = 0

        def select(self, columns):
            assert columns == "*"
            self.reads += 1
            self.response = [] if self.reads == 1 else [existing]
            return self

        def eq(self, field, value):
            assert (field, value) == ("id", MOCK_USER["id"])
            return self

        def upsert(self, row, *, on_conflict, ignore_duplicates):
            assert row["id"] == MOCK_USER["id"]
            assert on_conflict == "id" and ignore_duplicates
            self.response = []
            return self

        def execute(self):
            return SimpleNamespace(data=self.response)

    table = Table()
    monkeypatch.setattr(profile_service, "is_supabase_configured", lambda: True)
    monkeypatch.setattr(profile_service, "get_supabase_admin_client", lambda: SimpleNamespace(table=lambda _: table))
    assert profile_service.get_or_create_profile(MOCK_USER["id"], MOCK_USER["email"]).full_name == "Saved name"


def test_protected_endpoints_require_auth():
    """Verify that unauthenticated requests return 401 Unauthorized."""
    # Profile ME
    resp = client.get("/api/v1/profile/me")
    assert resp.status_code == 401
    assert "detail" in resp.json()

    # Logout
    resp = client.post("/api/v1/auth/logout")
    assert resp.status_code == 401

    # Change password
    resp = client.post(
        "/api/v1/auth/change-password",
        json={"current_password": "oldPassword1", "new_password": "newPassword2"},
    )
    assert resp.status_code == 401

    # Reset password
    resp = client.post(
        "/api/v1/auth/reset-password",
        json={"new_password": "newPassword2"},
    )
    assert resp.status_code == 401

    # Update profile
    resp = client.patch(
        "/api/v1/profile/me",
        json={"full_name": "New Name"},
    )
    assert resp.status_code == 401

    # Avatar upload
    resp = client.post(
        "/api/v1/profile/avatar",
        files={"file": ("avatar.png", b"fake-png-bytes", "image/png")},
    )
    assert resp.status_code == 401


def test_forgot_password_endpoint():
    """Verify that forgot password endpoint requires registration and accepts valid email."""
    # 1. Unregistered email -> 404
    unreg_resp = client.post(
        "/api/v1/auth/forgot-password",
        json={"email": "unregistered.forgot@example.com"},
    )
    assert unreg_resp.status_code == 404
    assert "please sign up first" in unreg_resp.json()["detail"].lower()

    # 2. Register account first
    client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Reset User",
            "email": "reset.user@example.com",
            "password": "password123",
        },
    )

    # 3. Registered email -> 200
    resp = client.post(
        "/api/v1/auth/forgot-password",
        json={
            "email": "reset.user@example.com",
            "redirect_to": "http://localhost:8080/#/reset-callback",
        },
    )
    assert resp.status_code == 200
    assert "password reset link sent" in resp.json()["message"].lower()

    # 4. Invalid email format -> 422
    bad_resp = client.post("/api/v1/auth/forgot-password", json={"email": "not-an-email"})
    assert bad_resp.status_code == 422


def test_auth_providers_endpoint():
    """Verify that /api/v1/auth/providers returns boolean status for OAuth providers."""
    resp = client.get("/api/v1/auth/providers")
    assert resp.status_code == 200
    data = resp.json()
    assert "google" in data
    assert "apple" in data
    assert isinstance(data["google"], bool)
    assert isinstance(data["apple"], bool)


def test_signup_validation():
    """Test validation rules on signup."""
    # Password too short (< 8 chars) or lacking letters/numbers
    resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Short Pass User",
            "email": "shortpass@example.com",
            "password": "123",
        },
    )
    assert resp.status_code in (400, 422)

    # Invalid email format
    resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Bad Email User",
            "email": "not-an-email",
            "password": "securePassword123",
        },
    )
    assert resp.status_code == 422

    # Invalid full name with numbers
    resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "John123 Doe",
            "email": "johndoe@example.com",
            "password": "securePassword123",
        },
    )
    assert resp.status_code == 422

    # Password without numbers
    resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Valid Name",
            "email": "validname@example.com",
            "password": "onlyletterspassword",
        },
    )
    assert resp.status_code == 422

    # Password with leading/trailing space
    resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Valid Name",
            "email": "validname@example.com",
            "password": " password123 ",
        },
    )
    assert resp.status_code == 422


def test_unregistered_email_login_returns_404():
    """Verify that attempting to log in with an unregistered email returns HTTP 404."""
    resp = client.post(
        "/api/v1/auth/login",
        json={
            "email": "completely.unregistered.user@example.com",
            "password": "password123",
        },
    )
    assert resp.status_code == 404
    detail = resp.json()["detail"].lower()
    assert "please sign up first" in detail or "no account found" in detail


def test_registered_user_wrong_password_returns_401():
    """Verify that attempting to log in with a registered email but wrong password returns HTTP 401."""
    # Ensure account exists
    signup_resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Registered User",
            "email": "registered.user@example.com",
            "password": "password123",
        },
    )
    assert signup_resp.status_code in (200, 201)

    # Try login with wrong password
    resp = client.post(
        "/api/v1/auth/login",
        json={
            "email": "registered.user@example.com",
            "password": "wrongPassword99",
        },
    )
    assert resp.status_code == 401
    detail = resp.json()["detail"].lower()
    assert "incorrect email or password" in detail


def test_signup_and_login_flow():
    """Test standard signup and login endpoints."""
    # Signup
    signup_resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Fawad Alex",
            "email": "fawad@example.com",
            "password": "password123",
        },
    )
    assert signup_resp.status_code in (200, 201)
    signup_data = signup_resp.json()
    assert "access_token" in signup_data
    assert signup_data["user"]["full_name"] == "Fawad Alex"
    assert signup_data["user"]["email"] == "fawad@example.com"

    # Login
    login_resp = client.post(
        "/api/v1/auth/login",
        json={
            "email": "fawad@example.com",
            "password": "password123",
        },
    )
    assert login_resp.status_code == 200
    login_data = login_resp.json()
    assert "access_token" in login_data
    assert login_data["user"]["email"] == "fawad@example.com"


def test_authenticated_profile_and_settings_endpoints():
    """Test profile retrieval, patch, and avatar endpoints with an authenticated user override."""
    app.dependency_overrides[get_current_user] = override_get_current_user
    try:
        # GET profile/me
        resp = client.get("/api/v1/profile/me")
        assert resp.status_code == 200
        data = resp.json()
        assert data["id"] == "test-user-123"
        assert data["email"] == "testuser@example.com"

        # PATCH profile/me (updating experience_mode, theme_mode, phone, preferences)
        patch_resp = client.patch(
            "/api/v1/profile/me",
            json={
                "full_name": "Fawad Updated",
                "phone": "+923001234567",
                "experience_mode": "work",
                "theme_mode": "dark",
                "summary_length": "long",
                "notifications_enabled": False,
            },
        )
        assert patch_resp.status_code == 200
        patch_data = patch_resp.json()
        assert patch_data["full_name"] == "Fawad Updated"
        assert patch_data["phone"] == "+923001234567"
        assert patch_data["experience_mode"] == "work"
        assert patch_data["theme_mode"] == "dark"
        assert patch_data["summary_length"] == "long"
        assert patch_data["notifications_enabled"] is False

        # POST profile/avatar - Reject invalid content type
        bad_file = io.BytesIO(b"dummy text file content")
        bad_avatar_resp = client.post(
            "/api/v1/profile/avatar",
            files={"file": ("test.txt", bad_file, "text/plain")},
        )
        assert bad_avatar_resp.status_code == 400

        # A valid upload must fail honestly when durable storage is unavailable.
        png_file = io.BytesIO(b"\x89PNG\r\n\x1a\n" + b"\x00" * 100)
        avatar_resp = client.post(
            "/api/v1/profile/avatar",
            files={"file": ("avatar.png", png_file, "image/png")},
        )
        assert avatar_resp.status_code == 503
        assert client.patch("/api/v1/profile/me", json={"avatar_url": ""}).status_code == 503
        assert client.patch("/api/v1/profile/me", json={"avatar_url": "https://example.com/photo.png"}).status_code == 400

        # POST auth/logout
        logout_resp = client.post("/api/v1/auth/logout")
        assert logout_resp.status_code == 200
        assert logout_resp.json()["message"] == "Signed out successfully"

        # POST auth/reset-password
        reset_resp = client.post(
            "/api/v1/auth/reset-password",
            json={"new_password": "BrandNewPass999"},
        )
        assert reset_resp.status_code == 200
        assert "password reset successfully" in reset_resp.json()["message"].lower()

    finally:
        app.dependency_overrides.clear()


def test_reset_password_invalidates_old_password_and_accepts_new():
    """Verify that resetting password permanently replaces the old password."""
    # 1. Sign up user
    email = "passreplace.user@example.com"
    old_pass = "OldPassword123"
    new_pass = "NewPassword456"

    signup_resp = client.post(
        "/api/v1/auth/signup",
        json={
            "full_name": "Password Replace User",
            "email": email,
            "password": old_pass,
        },
    )
    assert signup_resp.status_code == 201
    user_id = signup_resp.json()["user"]["id"]

    # 2. Login with old password succeeds
    login_resp = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": old_pass},
    )
    assert login_resp.status_code == 200

    # 3. Reset password to new_pass using authenticated recovery session
    def override_recovery_user():
        return {
            "id": user_id,
            "sub": user_id,
            "email": email,
            "user_metadata": {"full_name": "Password Replace User"},
        }

    app.dependency_overrides[get_current_user] = override_recovery_user
    try:
        reset_resp = client.post(
            "/api/v1/auth/reset-password",
            json={"new_password": new_pass},
        )
        assert reset_resp.status_code == 200
        assert "password reset successfully" in reset_resp.json()["message"].lower()
    finally:
        app.dependency_overrides.clear()

    # 4. Login with OLD password must be rejected (401)
    old_login_resp = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": old_pass},
    )
    assert old_login_resp.status_code == 401
    assert "incorrect email or password" in old_login_resp.json()["detail"].lower()

    # 5. Login with NEW password succeeds (200)
    new_login_resp = client.post(
        "/api/v1/auth/login",
        json={"email": email, "password": new_pass},
    )
    assert new_login_resp.status_code == 200
    assert new_login_resp.json()["access_token"] is not None
