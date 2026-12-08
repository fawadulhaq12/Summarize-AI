# Summarize AI — AI-Powered Study and Productivity Assistant

Summarize AI is a cross-platform study and productivity assistant built using Flutter (Material 3), Riverpod, and GoRouter. Designed to scale seamlessly across Android, iOS, and Web from a single codebase.

---

## 🚀 Key Highlights & Architectural Features

- **Cross-Platform**: Full responsiveness for Mobile (<600px), Tablet (600–1024px with Navigation Rail), and Desktop Web (>1024px with constrained width layout).
- **State Management**: **Riverpod 2.6** is the single source of truth across all features (`AsyncNotifier`, `ProviderScope`, `StateProvider`).
- **Declarative Navigation**: **GoRouter 14.8** with named routes, redirect guards, authentication/onboarding state listeners, and `StatefulShellRoute.indexedStack` preserving state across 5 main branches.
- **Backend Readiness**: Clean repository pattern separating domain contracts (`AuthRepository`, `DashboardRepository`, `NotificationsRepository`) from concrete implementations and local data sources, ready for FastAPI and PostgreSQL backend integration.
- **Modern Design System**: Custom design tokens matching the RecallAI visual specification:
  - Primary: `#4355F5`
  - Primary Dark: `#2839C7`
  - Secondary: `#7885FF`
  - Background: `#F8FAFF`
  - Surface: `#FFFFFF`
  - 8-point spacing system (`4, 8, 12, 16, 24, 32, 40`)
  - Typography powered by Google Fonts (Inter)

---

## 📱 Implemented Screens

1. **Screen 1 — Splash Screen (`/splash`)**:
   - Deep blue gradient background with AI psychology brain badge
   - RecallAI branding, tagline, and animated feature badges (Summaries, MCQs, Tasks)
   - Central hero character badge with floating AI feature cards
   - Adapts to all screen heights with zero overflow
   - "Get Started" navigates to Onboarding

2. **Screen 2 — Onboarding (`/onboarding`)**:
   - Swipeable carousel (`PageView`) showcasing key AI capabilities:
     1. Summarize documents
     2. Generate practice questions
     3. Check document similarity
     4. Manage tasks and study reminders
   - Dot indicators, "Back" and "Next" controls, and "Skip" button
   - Persists completion status in local storage (`SharedPreferences`)

3. **Screen 3 — Login (`/login`)**:
   - RecallAI branded header with email and password inputs
   - Real-time form validation and password visibility toggle
   - Mock authentication integration with session persistence
   - Social sign-in buttons for Google and Apple
   - Seamless navigation to Sign Up and Forgot Password dialog

4. **Screen 4 — Sign Up (`/signup`)**:
   - Registration with Full Name, Email, Password, and Password Confirmation
   - Terms & Conditions agreement checkbox validation
   - Form error handling with user feedback
   - Navigates to Profile Selection on registration

5. **Screen 5 — Profile Type Selection (`/profile-type`)**:
   - Selectable cards for **Student** (Academic Focus: exam prep, concept understanding, MCQ practice, spaced repetition) and **Professional** (Productivity Focus: document analysis, report summarization, industry skill mastery)
   - Radio state managed via Riverpod
   - Saves selection and transitions to the Home Dashboard

6. **Screen 6 — Home Dashboard (`/home`)**:
   - Personalized greeting (`Hello, [User]! 👋`) and user avatar
   - Quick search bar for documents and AI prompts
   - 4 Quick Action cards: *Upload Document*, *AI Chat*, *Study Plan*, *New Task*
   - Today's Overview statistics: *Study Sessions*, *Tasks Due*, *MCQs Completed*, *Day Streak*
   - Recent Documents list with progress and timestamps
   - Upcoming Study Sessions schedule
   - Adaptive layout: single-column on mobile/tablet, 2-column wide layout on desktop with study activity chart and subject progress

7. **Screen 7 — Navigation Drawer & Shell**:
   - Persistent `StatefulShellRoute` with 5 branches: Home, Library, Study, Tasks, Profile
   - Interactive Navigation Drawer on mobile with active route highlighting:
     - Home, Documents, Study, Tasks, Analytics, Plagiarism Checker, Notifications, Settings, Sign Out
   - Closes automatically before navigating
   - Adaptive Navigation Rail on Tablet & Desktop

8. **Screen 8 — Notifications (`/notifications`)**:
   - Notification center with unread count badge
   - Multi-category filter pills: *All*, *Study*, *Tasks*, *System*
   - Actions to mark individual notifications as read, mark all as read, and delete
   - Empty state when filters return no notifications
   - Navigation links to related features (Study, Tasks, Documents, Plagiarism)

---

## 📂 Project Structure

```text
lib/
├── main.dart                                 # App entry point & storage initialization
├── app/
│   ├── app.dart                              # Root RecallAiApp with MaterialApp.router
│   ├── router/
│   │   ├── app_router.dart                   # GoRouter configuration & redirect guards
│   │   ├── route_names.dart                  # Strongly-typed route names
│   │   └── route_paths.dart                  # URL paths for deep linking
│   └── theme/
│       ├── app_colors.dart                   # Design tokens & gradients
│       ├── app_spacing.dart                  # 8-point spacing tokens & shadows
│       ├── app_theme.dart                    # Material 3 light theme
│       └── app_typography.dart               # Inter font hierarchy
├── core/
│   ├── constants/app_constants.dart          # Storage keys and breakpoints
│   ├── errors/failures.dart                  # Domain failures
│   ├── extensions/context_extensions.dart    # MediaQuery and theme helpers
│   ├── network/dio_client.dart               # Dio HTTP client for future REST API
│   ├── storage/storage_service.dart          # SharedPreferences wrapper
│   └── widgets/                              # Reusable UI components
│       ├── app_button.dart
│       ├── app_card.dart
│       ├── app_empty_state.dart
│       ├── app_error_view.dart
│       ├── app_loading.dart
│       ├── app_scaffold.dart
│       └── app_text_field.dart
├── features/
│   ├── onboarding/                           # Splash & Onboarding
│   ├── authentication/                       # Login & Signup with AuthRepository
│   ├── profile/                              # Profile Type & Account
│   ├── dashboard/                            # Home dashboard & widgets
│   ├── navigation/                           # Shell, Drawer, BottomNav & NavRail
│   ├── notifications/                        # Notification center & filters
│   ├── documents/                            # Documents & Library
│   ├── study/                                # Study Center (MCQs, Flashcards)
│   ├── tasks/                                # Task Manager
│   ├── analytics/                            # Analytics & Performance
│   ├── plagiarism/                           # Plagiarism & Similarity
│   └── settings/                             # Preferences & Security
└── shared/
    ├── providers/core_providers.dart         # DI providers for repos and storage
    └── widgets/coming_soon_screen.dart       # Modular placeholder screen
```

---

## 🛠️ Getting Started & Running the Project

### Prerequisites
- Flutter SDK (3.29.x / Dart 3.7+ compatible)
- Chrome / Edge (for Web development)
- Android Studio / Xcode (for device emulation)

### Setup & Installation
```bash
# 1. Install dependencies
flutter pub get

# 2. Run code generation (if modifying models)
dart run build_runner build --delete-conflicting-outputs

# 3. Analyze codebase for lint issues
flutter analyze

# 4. Run the automated test suite (Unit, Widget, Navigation & Responsive Overflow)
flutter test

# 5. Run the application locally
flutter run -d chrome     # Run on Web
flutter run -d windows    # Run on Windows Desktop
flutter run               # Run on connected mobile device or emulator

# 6. Build production bundles
flutter build web
```

---

## 🧪 Testing Verification

The project includes 49 automated tests covering:
- **Unit Tests**:
  - `auth_test.dart`: Login, registration, profile type updates, logout, onboarding flags
  - `dashboard_test.dart`: Mock repository data integrity and metrics
  - `notifications_test.dart`: Filtering, mark-as-read, mark-all, deletion
- **Widget Tests**:
  - `widget_test.dart`: Rendering and interactive validation of all 8 screens
- **Navigation & Integration Tests**:
  - `navigation_flow_test.dart`: Complete end-to-end flow from Splash → Onboarding → Login → Signup → Profile Type → Home Dashboard → Drawer Navigation
  - `navigation_flow_test.dart`: Branch switching across all 5 navigation tabs with state preservation
- **Responsive Overflow Tests**:
  - `responsive_overflow_test.dart`: Multi-screen layout verification with zero RenderFlex overflows across 4 standard form factors:
    - Android Small: `360 x 640`
    - Modern iPhone: `390 x 844`
    - Tablet / iPad: `768 x 1024`
    - Desktop Web: `1440 x 900`
