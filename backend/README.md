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
```
backend/
├── app/
│   ├── __init__.py
│   ├── main.py                     # FastAPI application setup, CORS, error handling
│   ├── api/
│   │   ├── __init__.py
│   │   └── v1/
│   │       ├── __init__.py
│   │       ├── router.py           # Central v1 route aggregator
│   │       └── endpoints/
│   │           ├── __init__.py
│   │           └── health.py       # Health check (GET /api/v1/health)
│   ├── core/
│   │   ├── __init__.py
│   │   ├── config.py               # Pydantic BaseSettings (.env loader)
│   │   └── supabase_client.py      # Supabase client helper and factory
│   ├── models/                     # Database models (Auth, Profiles, Documents, etc.)
│   ├── schemas/                    # Pydantic request/response schemas
│   └── services/                   # Business logic and external service integrations
├── tests/
│   ├── __init__.py
│   └── test_health.py              # Health check and endpoint tests
├── .env.example                    # Environment template
├── .gitignore                      # Git ignore rules for Python / virtual environments
├── requirements.txt                # Production and test dependencies
└── README.md                       # Setup and developer guide
```

---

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
Copy `.env.example` to `.env`:
```bash
cp .env.example .env
```
*(On Windows PowerShell: `Copy-Item .env.example .env`)*

Update the `.env` file with your actual Supabase project URL and keys when ready:
```env
APP_NAME=Summarize AI API
APP_ENV=development
SUPABASE_URL=https://your-project-id.supabase.co
SUPABASE_ANON_KEY=your-actual-anon-key
SUPABASE_SERVICE_ROLE_KEY=your-actual-service-role-key
CORS_ORIGINS=http://localhost:3000,http://localhost:8080,http://127.0.2.2:8000
```

### 5. Run the Local Development Server
```bash
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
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

For local USB development only, run FastAPI on port 8000 and use `adb reverse tcp:8000 tcp:8000` with `--dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1`. The USB build depends on the PC server and the reverse mapping. The default debug address `10.0.2.2` is for the Android emulator.

---

## Running Automated Tests
```bash
pytest
```
Or to run with verbose output:
```bash
pytest -v tests/
```
