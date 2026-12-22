# Summarize AI — Master Project Context

## Purpose and current state

Summarize AI is a final-year project for document-based learning and personal productivity. Its primary feature is Smart Study Notifications: a student chooses a document, a learning format and a schedule, then receives source-grounded revision material at the chosen times. The project also provides summarization, document management, practice, study progress and Daily Tasks. This document supersedes outdated architectural and branding descriptions in the existing README where they conflict with the current implementation.

Repository: [fawadulhaq12/Summarize-AI](https://github.com/fawadulhaq12/Summarize-AI). The active branch is `main`, tracking `origin/main`. The application baseline before this documentation commit was `7bda2d987c27545cc87f7ee4106e1866b474fd7d` (Improve study planner UX, recommendations and scheduling reliability). Local and remote baseline hashes matched when checked. Subsequent application work described below was present in the local working tree but was not yet published. The documentation is committed separately so it does not accidentally include unrelated pending application changes. Use `git status --short` and `git log -5 --oneline` to establish the live state before further development.

## Architecture and technology

| Layer | Current implementation |
| --- | --- |
| Client | Flutter, Dart SDK constraint `^3.9.2`, Material 3, Riverpod 2.6, GoRouter 14.8 and Dio 5.8 |
| Backend | FastAPI, Uvicorn, Pydantic v2, Python 3.11 recommended, REST API under `/api/v1` |
| Identity and storage | Supabase Auth, PostgreSQL, owner-scoped queries, row-level security (RLS), Flutter secure storage and server-side Supabase service access |
| AI | Google Gemini through `google-genai`, using configurable `GEMINI_MODEL` (source default `gemini-flash-latest`) and bounded model fallback |
| Document processing | PDF, DOCX, PPTX, TXT and Markdown extraction, pasted text, and web-content summarization where supported. Legacy DOC/PPT must be converted. Original extracted text is retained for learning generation. |
| Notifications | Android native Kotlin/Flutter method channel; development Chrome Web Push with a service worker; authenticated progress and delivery tracking |
| Local job storage | Backend SQLite database for durable creation jobs, generation checkpoints and Chrome push state. Includes private push key material and must remain ignored. |
| Testing | Flutter unit/widget tests, Node service-worker tests, Pytest, FastAPI TestClient and selected live Supabase/Gemini integration checks |

Primary structure:

```text
lib/
  main.dart, app/             Bootstrap, routing, theme and app-wide coordinators
  core/                      HTTP, storage, Supabase config, reusable UI
  shared/providers/          Shared dependency injection and state
  features/                  Authentication, profile, dashboard, summarizer, documents,
                             study, study_plan, notifications, tasks, quiz, flashcards,
                             concepts, smart_recall, curriculum, action_items and others
backend/
  app/main.py                FastAPI entry point, CORS, lifecycle and push sweep
  app/api/v1/endpoints/      HTTP endpoints and ownership checks
  app/core/                  Configuration, Supabase client and authentication helpers
  app/schemas/               Typed API contracts
  app/services/              Extraction, AI, coverage, schedule, jobs, push and progress
  migrations/                Ordered, additive SQL changes
  scripts/                   Development notification fixtures and preview helpers
  tests/                     Backend regression and integration-oriented tests
android/app/src/main/kotlin/com/summarizeai/summarizeai/
                             Native alarm receivers, notification interactions and sync
web/study-push/              Chrome worker scope and assets
web/study-push.js            Browser push integration
test/{unit,widget,web}/      Client regression suites
supabase_setup.sql           Initial database schema, policies and auth trigger
```

The normal client flow is UI → Riverpod provider/controller → repository → Dio → authenticated FastAPI endpoint → Supabase or Gemini. The Study Planner, document, task, standalone quiz, flashcard and concept providers use their real API implementations. Mock repositories still exist in the repository for tests and historical scaffolding. Source-based curriculum/action-item features use local storage where appropriate. The dashboard repository supplies profile and quick-action data, while other providers obtain task and study information. There is no dedicated `/dashboard` backend router. Offline sync contains simulated/local behavior; complete offline synchronization has not been demonstrated. The generic coming-soon route still exists. Treat the similarity screen as document comparison rather than a comprehensive external plagiarism detection service.

## Implemented features and important invariants

### Authentication, documents and productivity

- Signup/sign-in, authenticated sessions, profile updates, password recovery/reset/change and provider configuration checks are implemented. Actual social sign-in availability depends on Supabase configuration. Delayed field-specific validation and auth error handling are part of the client flow.
- Text Summarizer supports extraction, Gemini generation, output display and stored summary history. The Library lists real saved content and supports search/filter, document details, rename and confirmed, owner-scoped deletion. Migration 009 adds atomic deletion previews/confirmation for linked academic records. Library upload remains removed from the affected screen.
- Standalone Quiz and Flashcards use `/practice` endpoints with durable owner-scoped practice records. Document concepts, action items and source-based curriculum features are present, with different persistence mechanisms as noted above.
- Daily Tasks includes real API CRUD, priority, filters, completion/reopening, due dates, daily progress, overdue calculations and reminder registration/cancellation. Device time uses local calendar dates. Task reminder delivery and study delivery have separate paths and identifiers.
- The product supports light and dark themes. Preserve the existing olive/cream palette (`#50732A`, `#2E4417`, `#F3F7EA`), dark surfaces, Inter typography, shared spacing and controls. Branding is Summarize AI; some internal identifiers and README text retain historical RecallAI naming. Do not rename packages merely to change visible branding.

### Study Planner and adaptive learning

The seven-step wizard is the central implementation:

1. Upload or select source material; extract actual readable content and prepare its stored source reference.
2. Select exactly one learning format: Quiz, Flashcards, Summary or Key Points. The selected card and API payload use one typed value.
3. Choose a calendar-based study period or explicitly apply a document-based recommendation.
4. Choose applicable weekdays and the daily FROM/TO window. Date/time restrictions depend on the current local clock and timezone.
5. Choose the minimum reminder interval (10, 15, 30 or 60 minutes, or custom positive whole minutes/hours) and maximum reminders per day. Numeric count can be edited directly and via the stepper. The maximum is an upper bound, with confirmation required when fewer sessions fit.
6. Configure content quantity, Concept Focus, quiz type/difficulty/lock, flashcards, summary length or key-points quantity as applicable.
7. Review source, schedule, planned reminders and review opportunities; edit settings or create the plan. Creation uses staged status, idempotent submission and a durable job/checkpoint. Saved content and notification registration are separate success conditions.

The recommendation is optional and never continuously overwrites manual input. `study_recommendations.py` uses document statistics and distinct evidence, topic count, estimated complexity, learning format, quantity and available dates/windows. Basic source-statistics analysis is the default; enhanced Gemini analysis can be enabled. Preferences and account delivery limits, existing plans and Quiet Hours influence feasibility. The result is checked using the real scheduler. Recommendations are engineering heuristics rather than experimentally established optimal learning schedules.

Calendar-day policy: a one-day plan ends on its selected date. Multi-day durations are inclusive calendar date ranges, in the user's timezone. No rolling 24-hour extension, expired timestamps, duplicate sessions or silent schedule changes. Flutter and FastAPI use the actual current time. Today can use the first future minute inside the selected window, even when its start has passed. Server UTC time is authoritative when accepting a schedule. Persist timezone identifiers and UTC instants. Respect selected weekdays, interval, daily count and the existing schedule limits (up to 90 calendar days, 240 sessions and 1,500 review opportunities). The frontend can configure future dates within the scheduler's existing limits. Keep the seven steps and preserve inputs on navigation or failure.

Content and coverage: `study_coverage.py` inventories source evidence, removes duplicate statements and identifies important definitions, formulas and other substantive material. Short summary sections can be grouped into bounded portions. `study_material.py` generates and validates typed Gemini outputs against source evidence; source excerpts can recover supported formats under certain failures. Quiz questions must use the configured answer structure and difficulty. Selected source sections and essential content remain covered. Learning content must never be fabricated to satisfy a quantity.

**Latest local changes (not yet included in baseline above):** the previous planner tried to fill each source section with the entire per-reminder quantity. In the current working tree, generation uses a shared, verified learning bank across selected source sections, with distinct items within each reminder and purposeful repetition between reminders. The source API returns estimated distinct-item capacity and evidence identifiers; client estimates recalculate when Concept Focus changes. The scheduler rejects excessive items per reminder while permitting repeated review opportunities. Quantity controls expose feasible values and the estimated minimum. The review labels the overall count as “Review opportunities”; concise warnings appear once, details are expandable, and deterministic content failures offer adjustments instead of a generic Retry. Further local changes include a grouped revision-calendar overview with plan/session actions, associated regression test, and explicit MaterialApp branding. Those pre-existing grouped-overview changes have not been reverified in the latest targeted test run.

### Smart notifications and history

- Study material is generated before delivery and stored with its assigned study sessions. Supabase persists plans, delivery preferences/logs and review progress. Notifications reference the assigned session, not an unrelated generated summary.
- Native Android delivery uses `StudyReminderReceiver.kt`, `StudyDeliveryJob.kt`, `StudyNotification.kt`, `StudyProgressSync.kt` and `MainActivity.kt`. Quiz uses native answer interactions where supported, flashcards reveal/advance/review, summaries and key points support excerpt/expansion and completion. It is designed to support work outside the wizard, with device limits and permissions affecting delivery.
- Chrome uses stored subscriptions, a server-side sweep every five seconds in local/development environments, durable dispatch records and service-worker notification actions. The browser registers its subscription with the authenticated backend. Quiz options/actions are limited by native Chrome capabilities. It is currently development-oriented (`APP_ENV` local/dev/development); public production deployment, iOS Safari push and closed-browser behavior on all platforms are not established. Record dispatch acceptance separately from display or interaction.
- Plans support editing, pause/resume, cancellation, history, progress and constrained rescheduling. Account preferences include global daily limits, Quiet Hours, smart revision and adaptive difficulty. Native notification permission, exact alarms, OS background behavior, browser notification settings, backend availability and device connectivity all matter. Preserve privacy, owner checks, progress idempotency and task/study separation.

## Backend APIs and database

FastAPI registers the following route groups under `/api/v1`:

| Group | Main responsibilities |
| --- | --- |
| `/health`, `/ready` | Process health and configured-service readiness |
| `/auth`, `/profile` | Auth and profile management |
| `/summaries`, `/documents` | Summarization, history, source documents, similarity, grounded questions and atomic library deletion |
| `/study-plans` | Source preparation, recommendations, creation jobs, plans, scheduling, events, history, progress and delivery controls |
| `/study-push` | Chrome subscription, developer preview, receipts and interaction |
| `/practice` | Concepts, standalone quiz sets/results and flashcard sets/reviews |
| `/tasks` | Owner-scoped CRUD, completion and reminder delivery |

The SQL schema is maintained through `supabase_setup.sql` and `backend/migrations/`:

| Migration | Purpose |
| --- | --- |
| Base setup | Profiles, documents, summaries, auth trigger and baseline policies |
| `001_study_planner.sql` | Study sources, plans, owner policies and stored session/progress data |
| `002_tasks.sql` | Task storage and user-scoped access |
| `003_profiles_backend_access.sql` | Server access to profiles while retaining current RLS |
| `004_document_summary_compatibility.sql` | Document/summary schema compatibility and grants |
| `005_document_source_types.sql` | Source-type support |
| `006_learning_practice.sql` | Standalone practice persistence |
| `007_study_delivery_policy.sql` | Account notification preferences, delivery log and atomic reservation function |
| `008_task_reminder_backend_access.sql` | Restricted service-role task-reminder access |
| `009_library_atomic_deletion.sql` | Owner-scoped atomic deletion preview and confirmed linked academic deletion |

A fresh Supabase project must have the base setup and applicable migrations applied in order. On an existing project, check schema and grants before applying missing migrations using the SQL Editor or supported migration workflow. Do not reset the database, disable RLS, or assume migration application from the presence of a file. Previous conversations recorded successful application of selected migrations, including 009. A complete current database-wide migration audit was not repeated for this context document. Actual recent Supabase study-source retrieval and plan persistence succeeded. Profile and task-dispatch grant issues remain listed below.

## Local setup and running

Use a Flutter SDK compatible with the project's Dart constraint, Python 3.11, Android SDK/platform-tools and JDK 17 if targeting Android, plus Chrome for local Web testing. Work from the repository root. For Windows PowerShell:

```powershell
git status --short
flutter pub get
Set-Location backend
python -m venv .venv                  # Fresh environment only
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
# Create backend/.env locally if absent and configure the variables below.
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
```

On an existing development PC, reuse the current virtual environment and backend process. In a second terminal from the repository root:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/v1/health
Invoke-RestMethod http://127.0.0.1:8000/api/v1/ready
flutter run -d chrome --web-port=7357 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

If Chrome opens a blank page and the debug console reports `Library not defined: org-dartlang-app:/web_entrypoint.dart` or receives HTML instead of `web_entrypoint.dart.js`, the Flutter 3.35.3 development module loader is failing before the application starts. The verified local alternative uses a compiled JavaScript build and the existing loopback origin:

```powershell
flutter build web --no-pub --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
backend\.venv\Scripts\python.exe -m http.server 7357 --bind 127.0.0.1 --directory build/web
```

Stop the previous development server before binding port 7357. Open `http://localhost:7357/` in Chrome. This launch mode requires rebuilding after code changes. The debug module-loader failure itself still needs SDK-level diagnosis if hot reload is required.

Local app: [http://127.0.0.1:7357](http://127.0.0.1:7357). Interactive backend docs: [http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs). These links work only when their local services are running. Use the same web origin consistently for Chrome notification subscriptions and auth redirects. Include that exact origin in backend `CORS_ORIGINS` and configure Supabase authentication redirects. For a web-server device instead of Chrome, `flutter run -d web-server --web-port=7357` with the same API define is supported. For release web builds, an explicitly configured HTTPS API or same-origin `/api/v1` reverse proxy is needed. No active public deployment was verified for this documentation.

Backend `.env` configuration (names only, never values):

- Required service settings: `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `GEMINI_API_KEY`.
- Optional/operational settings: `APP_ENV`, `API_V1_PREFIX`, `CORS_ORIGINS`, `GEMINI_MODEL`, `SUPABASE_JWKS_URL`, `SUPABASE_JWT_SECRET` (where required by the existing auth configuration), `STUDY_RECOMMENDATION_USE_GEMINI`, `STUDY_CREATION_DB_PATH` and optional `SMTP_*` settings for configured email delivery.
- Flutter may receive the project's public Supabase URL and anonymous key through `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_ANON_KEY=...` if required by local auth configuration. Only public client configuration belongs in a frontend bundle. Never pass the Supabase service-role key, Gemini API key, private push key, JWT signing secret, SMTP password or private credentials into the client.
- The browser API base override must include `/api/v1`.

### Native Android development (when explicitly requested)

The previously tested physical phone is a TECNO SPARK 7. Its wireless debugging address and ports change; discover the live address rather than using historical values. Pair with the displayed code only if necessary. Keep existing app data and authentication sessions.

```powershell
adb devices
flutter devices
adb -s <device-id> reverse tcp:8000 tcp:8000
flutter run -d <device-id> --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

For the Android emulator (when requested) the default API resolves to `10.0.2.2:8000/api/v1`. For a physical device, use the reverse mapping or a secure LAN connection with the correct API prefix. Do not use external tunneling for ordinary local Android tests. Chrome is the default when the user requests laptop-only testing. An Android build or install is not part of documentation work.

A phone build using `http://127.0.0.1:8000/api/v1` requires both the PC FastAPI process and an active `adb reverse tcp:8000 tcp:8000` mapping. The mapping may be lost when wireless debugging disconnects, the phone changes Wi-Fi address, or ADB restarts. After reconnecting, check `adb reverse --list` and restore the mapping if needed. Test `/api/v1/health` on the PC before troubleshooting authentication. Automatic app retries cannot recreate a PC-side ADB tunnel. Independent mobile use needs a continuously available HTTPS backend and a build configured with that endpoint.

## Tests and verified status

Commands for focused regression:

```powershell
# From backend/
.\.venv\Scripts\python.exe -m pytest -q tests/test_study_coverage.py tests/test_study_recommendations.py tests/test_study_plans.py tests/test_study_notifications.py

# From repository root
flutter test --no-pub test/unit/study_calendar_policy_test.dart test/widget/study_plan_frequency_test.dart test/widget/study_plan_creation_test.dart test/widget/study_schedule_review_test.dart test/widget/study_plan_recommendation_test.dart
flutter analyze
node --test test/web/study_push_worker_test.mjs
```

Full backend or Flutter suites may be run with `python -m pytest` and `flutter test` respectively when needed. These are setup/test instructions, not a claim those full suites ran during documentation work.

Latest documented Study Planner verification (local application work):

| Check | Result |
| --- | --- |
| Focused backend generation, coverage, recommendation, plan and notification tests | 122 passed |
| Focused Flutter calendar, wizard, review, frequency and recommendation tests | 45 passed across targeted runs, including the final frequency rerun after a label change |
| Responsive review widget tests | 320/360/390/430 logical pixels and increased text scale; light/dark cases passed |
| Live academic material | Two stored sources (497 words, moderate; 521 words, complex); actual source estimates matched the reported six short-summary portions and seventeen quiz coverage items |
| Real Gemini generation | Quiz, Flashcards, Summary and Key Points succeeded using selected sections of those two documents; quiz generated 30 reminders × 5 distinct questions per reminder with a reusable pool |
| Live Supabase | Isolated authenticated account, pasted source, recommendation, generated Summary plan creation, retrieval, two exact UTC timestamps and idempotent repeated submission passed; temporary account removed |
| Notification registration and interactions | Regression coverage exists; no actual OS-delivery observation was made for the latest fixes |

Earlier recommendation work on the previous baseline ran 104 backend tests and 31 Flutter tests, passed targeted Flutter analysis, and completed an authenticated upload and all-format recommendation API check. Do not merge these counts into a single full-suite total. Current documented tests were performed on local application changes and are historical results, not a fresh run for this documentation commit.

## Unresolved defects and next verification priorities

1. **Database grants:** latest live integration logged PostgreSQL `42501` for `public.profiles` service access and a separate task-reminder dispatch API error. Study-source and plan persistence worked. Investigate current schema/grants and ownership-scoped query failures before saying these subsystems are fully healthy. Migrations 003 and 008 are relevant; no permission changes were made in the latest planner work.
2. **Actual delivery:** verify near-future scheduled delivery, registration after plan edits, permission denial, background/app termination, device restart, duplicate interaction prevention and offline synchronization on the physical Android phone. Previous immediate previews reached the phone, but a low-memory kill affected the earlier scheduled-delivery test and wireless ADB repeatedly disconnected. A fully observed native end-to-end delivery after the latest build remains pending.
3. **Chrome and iOS:** check actual presentation and interactions with current service worker and authenticated push subscription. Production deployment and iPhone Safari push support remain unverified. The local web push service requires the backend process; do not equate database rows, accepted dispatch or previews with observed OS notifications.
4. **Pending local application changes:** publish separately when requested after reviewing the complete Git diff, including the grouped revision overview. A new remote checkout of the documentation commit may not contain those changes. Current coverage counts remain estimates, and model output may still require genuine temporary retries or a user-confirmed reduction in overambitious per-reminder quantities. Recheck unusual documents and narrow Concept Focus choices.
5. **Other features:** full regression of social authentication, app-wide dark theme, offline sync, all Library deletion variants and all Task lifecycle scenarios was not rerun in the latest planner work. Existing source-based/local auxiliary modules and the generic placeholder route need individual verification for any claims of completeness. The root README contains legacy references and is out of date; this context reflects the inspected code.

## Development constraints and handoff rules

- Preserve the seven-step wizard, existing branding, navigation, light/dark themes, shared design components and working business logic. Scope changes to genuine defects or explicitly requested features.
- Protect original user documents, records, credentials and Supabase RLS. Use an isolated account for live testing. Confirm destructive database scope before performing deletion. Prefer additive migrations and verify whether they have actually run.
- Never restore mocks to hide a failed production operation. Distinguish a successful empty query from a failed query and a stored plan from genuine notification delivery. Treat scheduling constraints and essential source coverage as shared frontend/backend rules.
- Keep `.env`, APK/AAB files, signing material, local SQLite state, build directories, virtual environments, logs, caches and private keys out of Git. Git already ignores these common paths. Do not force-push, discard local changes, or stage unrelated files.
- Use a focused test set and actual account/device integration as appropriate. Record precise pass counts and limitations. Limit unnecessary AI requests and avoid repeated builds. Only involve the user for required authorization, phone pairing/permissions or essential external configuration.
