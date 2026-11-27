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

---

## Running Automated Tests
```bash
pytest
```
Or to run with verbose output:
```bash
pytest -v tests/
```
