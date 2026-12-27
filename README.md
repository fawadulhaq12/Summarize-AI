# Summarize AI

Turn lecture notes into a study plan. Upload a document, choose what to practise and set a study window. Summarize AI uses the original material to prepare scheduled summaries, flashcards, quiz questions or key points.

[Project structure](#project-structure) · [Local setup](#local-setup) · [Backend guide](backend/README.md) · [Architecture and scheduling](docs/PROJECT_CONTEXT.md)

## Student workflow

| Area | What you can do |
| --- | --- |
| Text Summarizer | Paste text or upload PDF, PPTX, DOCX or TXT files. Choose length, difficulty and focus, then copy, download or revisit summaries. |
| Study Planner | Select source sections, learning format, dates, study days, reminder hours and frequency. Review the schedule before saving. |
| Study sessions | Open assigned material, answer quizzes and review saved results. Progress tracks completion separately from quiz accuracy. |
| Notifications | Follow study reminders and task alerts. Available notification actions depend on the device and browser. |
| Daily Tasks | Schedule tasks with priorities and reminders, filter by status and undo completion. |
| Library | Find saved documents, inspect details and manage linked study material. |

## Architecture

Flutter uses Riverpod for state, GoRouter for navigation and Dio for API requests. FastAPI validates the user's Supabase session and coordinates document extraction, Gemini generation and PostgreSQL persistence. A local SQLite store keeps preparation jobs and web push state across backend restarts.

## Project structure

```text
Summarize-AI/
├── lib/
│   ├── main.dart              Flutter entry point
│   ├── app/                   Routing, theme and app coordination
│   ├── core/                  Networking, storage, services and shared UI
│   ├── features/              Feature modules grouped by student workflow
│   └── shared/                Shared providers and dependencies
├── assets/                    Branding and illustrations
├── android/                   Android host, alarms and notification actions
├── web/                       Browser host and study push service worker
├── ios/                       iOS host
├── linux/ macos/ windows/     Desktop runners
├── backend/
│   ├── app/                   FastAPI routes, schemas and services
│   ├── migrations/            Ordered Supabase SQL migrations
│   ├── scripts/               Notification development tools
│   └── tests/                 Python tests
├── supabase_setup.sql         Initial Supabase schema and policies
├── test/                      Flutter, browser and Windows regression tests
├── docs/                      Architecture and development notes
├── run_local_web.ps1          FastAPI and Chrome launcher
├── start_defense.ps1          Local Android demo launcher
└── watch_device.ps1           Device connection monitoring
```

For planner changes, start in [study_plan](lib/features/study_plan) and [study](lib/features/study). Follow requests through [networking](lib/core/network) to the [study plan endpoints](backend/app/api/v1/endpoints/study_plans.py) and [backend services](backend/app/services).

## Local setup

Use Flutter with Dart `^3.9.2`, Python 3.11 and a Supabase project. Gemini generation requires a server-side API key.

1. For a fresh database, review and apply [supabase_setup.sql](supabase_setup.sql), then the [numbered migrations](backend/migrations) in order. On an existing database, check the schema and apply only missing migrations.
2. Create `backend/.env` using the [backend configuration guide](backend/README.md#4-configure-environment-variables). Keep service credentials on the server.
3. From the repository root in Windows PowerShell, run the following once per checkout.

```powershell
flutter pub get
py -3.11 -m venv backend\.venv
.\backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
```

### Chrome

Run `.\run_local_web.ps1` from the repository root. It checks FastAPI readiness, starts the backend if needed and opens [localhost:7357](http://localhost:7357). Keep the terminal open. The [API explorer](http://127.0.0.1:8000/docs) runs on port 8000.

### Android development

Authorize the device over USB or pair it using Android wireless debugging. Select it in Android Studio and run the Flutter debug configuration. For an already installed local debug app, run `.\start_defense.ps1`. Use `-DeviceSerial` when multiple phones are connected.

Local Android builds use `http://127.0.0.1:8000/api/v1` through ADB reverse. The PC backend and forwarding must remain available. See [Android setup](backend/README.md#physical-android-phones) for details.

## Development checks

```powershell
flutter analyze
flutter test
node --test test/web/study_push_permission_test.mjs test/web/study_push_worker_test.mjs
Push-Location backend
.\.venv\Scripts\python.exe -m pytest tests
Pop-Location
```

Use a separate test project for live integrations. Check test requirements before running cases that access Supabase or Gemini.
