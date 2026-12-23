import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


def test_root_endpoint():
    """Verify the root greeting endpoint responds with 200 OK and valid links."""
    response = client.get("/")
    assert response.status_code == 200
    data = response.json()
    assert "message" in data
    assert "api_v1_health" in data
    assert data["api_v1_health"] == "/api/v1/health"


def test_health_check_endpoint():
    """Verify GET /api/v1/health returns 200 OK with expected JSON structure."""
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    data = response.json()

    assert data["status"] == "healthy"
    assert "app_name" in data
    assert "environment" in data
    assert "supabase_configured" in data
    assert "timestamp" in data
    assert isinstance(data["supabase_configured"], bool)


def test_readiness_check_endpoint():
    """Verify GET /api/v1/ready accurately reflects service readiness."""
    response = client.get("/api/v1/ready")
    # In development/test with placeholder Supabase credentials, returns 503 not_ready
    assert response.status_code in (200, 503)
    data = response.json()
    assert "status" in data
    assert "supabase_configured" in data
    assert "details" in data
    assert "timestamp" in data
    if not data["supabase_configured"]:
        assert response.status_code == 503
        assert data["status"] == "not_ready"
    else:
        assert response.status_code == 200
        assert data["status"] == "ready"
def test_cors_accepts_local_chrome_only_in_development():
    from app.core.config import Settings

    configured = '["https://web.example.test"]'
    dev = Settings(_env_file=None, ENVIRONMENT="development", CORS_ORIGINS=configured)
    production = Settings(_env_file=None, ENVIRONMENT="production", CORS_ORIGINS=configured)
    assert dev.allowed_origins == ["https://web.example.test", "http://localhost:7357", "http://127.0.0.1:7357"]
    assert production.allowed_origins == ["https://web.example.test"]

