import logging
import uuid
from typing import Any, Dict, Optional
import jwt
from jwt import PyJWKClient
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from app.core.config import settings

logger = logging.getLogger(__name__)

security = HTTPBearer(auto_error=False)

# Cached JWKS client
_jwk_client: Optional[PyJWKClient] = None
_jwk_client_url: Optional[str] = None


def get_jwk_client() -> Optional[PyJWKClient]:
    """Returns a cached, thread-safe instance of PyJWKClient for the configured JWKS URL."""
    global _jwk_client, _jwk_client_url
    jwks_url = settings.resolved_jwks_url
    if not jwks_url:
        return None
    if _jwk_client is None or _jwk_client_url != jwks_url:
        _jwk_client = PyJWKClient(
            jwks_url,
            cache_keys=True,
            max_cached_keys=16,
            cache_jwk_set=True,
            lifespan=3600,
        )
        _jwk_client_url = jwks_url
    return _jwk_client


def verify_token(token: str) -> Dict[str, Any]:
    """
    Cryptographically verifies a Supabase JWT access token.
    Supports asymmetric JWKS (RS256, ES256) and symmetric secret (HS256).
    Validates expiration, audience, issuer (if configured), and subject (valid UUID).
    Raises HTTPException(401) on any validation failure.
    """
    try:
        unverified_headers = jwt.get_unverified_header(token)
    except Exception as exc:
        logger.warning(f"Malformed JWT header: {exc}")
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Malformed authentication token.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    alg = unverified_headers.get("alg")
    supported_algorithms = ["RS256", "RS384", "RS512", "ES256", "ES384", "ES512", "HS256"]
    if not alg or alg not in supported_algorithms:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Unsupported token signing algorithm: {alg}",
            headers={"WWW-Authenticate": "Bearer"},
        )

    expected_issuer = settings.resolved_issuer
    expected_audience = "authenticated"

    options = {
        "verify_signature": True,
        "verify_exp": True,
        "verify_aud": True,
        "verify_iss": bool(expected_issuer),
        "require": ["exp", "sub"],
    }

    payload: Dict[str, Any] = {}

    if alg.startswith("RS") or alg.startswith("ES"):
        # Asymmetric signature verification via Supabase JWKS endpoint
        jwk_client = get_jwk_client()
        if not jwk_client:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="JWKS signing key service is not configured.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        try:
            signing_key = jwk_client.get_signing_key_from_jwt(token)
            payload = jwt.decode(
                token,
                signing_key.key,
                algorithms=[alg],
                audience=expected_audience,
                issuer=expected_issuer,
                options=options,
            )
        except jwt.ExpiredSignatureError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Authentication token has expired.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        except jwt.InvalidAudienceError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token audience.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        except jwt.InvalidIssuerError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token issuer.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        except Exception as exc:
            logger.warning(f"Asymmetric token verification failed: {exc}")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token signature or credentials.",
                headers={"WWW-Authenticate": "Bearer"},
            )

    elif alg == "HS256":
        # Symmetric signature verification via backend secret
        secret = (settings.SUPABASE_JWT_SECRET or "").strip()
        if not secret:
            logger.error("Token signed with HS256, but SUPABASE_JWT_SECRET is not configured.")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Symmetric token verification is not configured.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        try:
            payload = jwt.decode(
                token,
                secret,
                algorithms=["HS256"],
                audience=expected_audience,
                issuer=expected_issuer,
                options=options,
            )
        except jwt.ExpiredSignatureError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Authentication token has expired.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        except jwt.InvalidAudienceError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token audience.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        except jwt.InvalidIssuerError:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token issuer.",
                headers={"WWW-Authenticate": "Bearer"},
            )
        except Exception as exc:
            logger.warning(f"Symmetric token verification failed: {exc}")
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid token signature or credentials.",
                headers={"WWW-Authenticate": "Bearer"},
            )

    # Validate subject (sub)
    user_id = payload.get("sub")
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token subject ('sub') is missing.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Ensure subject represents a valid UUID
    try:
        uuid.UUID(str(user_id))
    except (ValueError, AttributeError, TypeError):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token subject ('sub') is not a valid user identifier.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    return payload


async def get_current_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(security),
) -> Dict[str, Any]:
    """
    Reusable FastAPI authentication dependency for protected endpoints.
    Extracts Bearer token from the Authorization header and validates cryptographic signature,
    expiration, audience, issuer, and user UUID claims.
    Returns authenticated user metadata:
      {
        "id": <user_uuid>,
        "email": <user_email>,
        "user_metadata": {...},
        "app_metadata": {...},
        "token": <bearer_token>,
      }
    """
    if not credentials or not credentials.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication credentials were not provided.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    token = credentials.credentials.strip()
    payload = verify_token(token)

    return {
        "id": str(payload["sub"]),
        "email": payload.get("email"),
        "user_metadata": payload.get("user_metadata") or {},
        "app_metadata": payload.get("app_metadata") or {},
        "token": token,
    }
