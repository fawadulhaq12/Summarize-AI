import os
import pytest

# Ensure testing environment variables before importing app
os.environ["APP_ENV"] = "test"
os.environ["ENVIRONMENT"] = "test"
os.environ["SUPABASE_URL"] = ""
os.environ["SUPABASE_ANON_KEY"] = ""
os.environ["SUPABASE_SERVICE_ROLE_KEY"] = ""

from app.core.config import settings

settings.APP_ENV = "test"
settings.SUPABASE_URL = ""
settings.SUPABASE_ANON_KEY = ""
settings.SUPABASE_SERVICE_ROLE_KEY = ""
