# Summarize AI — Backend API (FastAPI + Supabase)

High-performance, modular backend service for **Summarize AI** providing RESTful APIs for authentication, document processing, study planning, AI summarization, tasks, and notifications.

---

## Tech Stack
- **Framework:** [FastAPI](https://fastapi.tiangolo.com/) (Python 3.11+)
- **Database & Auth:** [Supabase](https://supabase.com/) (PostgreSQL + Supabase Auth)
- **ASGI Server:** [Uvicorn](https://www.uvicorn.org/)
- **Data Validation & Settings:** [Pydantic v2](https://docs.pydantic.dev/latest/) + `pydantic-settings`
- **Testing:** [Pytest](https://docs.pytest.org/) + `httpx` / `TestClient`

---

## Directory Layout

| Path | Responsibility |
| --- | --- |
| [app/main.py](app/main.py) | FastAPI startup, middleware and worker lifecycle |
| [app/api/v1/endpoints](app/api/v1/endpoints) | Auth, profile, documents, summaries, study plans, practice, notifications and tasks |
| [app/core](app/core) | Configuration, authentication and Supabase access |
| [app/schemas](app/schemas) | Request and response contracts |
| [app/services](app/services) | Document extraction, Gemini, scheduling, persistence and delivery |
| [migrations](migrations) | Numbered SQL updates after the [base schema](../supabase_setup.sql) |
| [scripts](scripts) | Notification preview and fixture tools |
| [tests](tests) | Regression and integration tests |

## Getting Started

### 1. Prerequisites
- Python 3.10+ (Python 3.11 recommended)
- `pip` or modern Python package manager

### 2. Set Up Virtual Environment

#### On Windows (PowerShell):
```powershell
cd backend
python -m venv .venv
.\.venv\Scripts\Activate.ps1
```

#### On macOS / Linux:
```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
```

### 3. Install Dependencies
```bash
pip install -r requirements.txt
```

### 4. Configure Environment Variables
Create `backend/.env` locally. Replace the placeholders with your project settings. Never commit this file or put service-role or Gemini keys in Flutter.

```env
APP_NAME=Summarize AI API
APP_ENV=development
SUPABASE_URL=https://your-project-id.supabase.co
SUPABASE_ANON_KEY=your-actual-anon-key
SUPABASE_SERVICE_ROLE_KEY=your-actual-service-role-key
GEMINI_API_KEY=your-gemini-api-key
CORS_ORIGINS=["http://localhost:7357","http://127.0.0.1:7357"]
```

### 5. Run the Local Development Server
```bash
uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

- **Interactive API Docs (Swagger UI):** [http://localhost:8000/docs](http://localhost:8000/docs)
- **Alternative Docs (ReDoc):** [http://localhost:8000/redoc](http://localhost:8000/redoc)
- **Health Check Endpoint:** [http://localhost:8000/api/v1/health](http://localhost:8000/api/v1/health)

On Windows, run `./run_local_web.ps1` from the project root to start or reuse FastAPI, check readiness, and open the Flutter development build in Chrome on port 7357.

### Physical Android phones

On Windows, a normal Android Studio Flutter Run or Debug build automatically checks the local FastAPI backend and establishes ADB reverse for port 8000 on connected authorized devices. The selected Flutter device receives the APK. The app defaults to `http://127.0.0.1:8000/api/v1` in development, including an emulator using ADB reverse. The shared **Summarize AI USB** run configuration also specifies that address explicitly. Wireless devices must first be paired and connected in Android Studio. A local monitor restores forwarding after reconnection and restarts FastAPI if it stops. `start_defense.ps1` remains available for emergency startup with the existing APK. With multiple physical devices, its interactive launch mode requires `-DeviceSerial`.

The backend Dockerfile can run on an existing Linux host using Docker or Podman. Build from `backend/`, pass the existing backend environment through runtime secrets, mount durable writable storage at `/data`, and terminate HTTPS at the host's reverse proxy. Run one instance so the SQLite preparation queue stays on a single durable volume. Set `CORS_ORIGINS` to the exact deployed web origin if the frontend uses a different origin. Use `/api/v1/health` for liveness and `/api/v1/ready` for configuration checks.

For a standalone Android app, host FastAPI at a stable HTTPS address reachable from both Wi-Fi and cellular networks. Configure its existing Supabase credentials and verify `/api/v1/health` and `/api/v1/ready` on that address before building. An Android release build requires the hosted API address.

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://<api-host>/api/v1
```

For local USB development only, run FastAPI on port 8000 and use `adb reverse tcp:8000 tcp:8000` with `--dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1`. The USB build depends on the PC server and the reverse mapping. Emulators use the same reverse mapping by default.

---

## Running Automated Tests
```bash
pytest
```
Or to run with verbose output:
```bash
pytest -v tests/
```
