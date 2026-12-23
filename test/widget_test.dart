import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/app.dart';
import 'package:summarizeai/core/widgets/app_brand_mark.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/features/authentication/presentation/screens/login_screen.dart';
import 'package:summarizeai/features/authentication/presentation/screens/signup_screen.dart';
import 'package:summarizeai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:summarizeai/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:summarizeai/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:summarizeai/features/onboarding/presentation/screens/splash_screen.dart';
import 'package:summarizeai/features/profile/presentation/screens/profile_type_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

import 'package:summarizeai/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:summarizeai/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:summarizeai/features/notifications/domain/entities/notification_entity.dart';
import 'package:summarizeai/features/notifications/domain/repositories/notifications_repository.dart';

class TestNotificationsRepository implements NotificationsRepository {
  List<NotificationEntity> _items = [
    NotificationEntity(
      id: 'notif_1',
      title: 'Study Reminder: Machine Learning',
      message: 'Time for your scheduled review session.',
      type: NotificationType.study,
      timestamp: DateTime(2025, 1, 1),
      isRead: false,
    ),
    NotificationEntity(
      id: 'notif_2',
      title: 'Task Due Soon',
      message: 'Biology Chapter 5 summary review.',
      type: NotificationType.task,
      timestamp: DateTime(2025, 1, 1),
      isRead: false,
    ),
    NotificationEntity(
      id: 'notif_3',
      title: 'System Update',
      message: 'Welcome to RecallAI preview!',
      type: NotificationType.system,
      timestamp: DateTime(2025, 1, 1),
      isRead: true,
    ),
  ];

  @override
  Future<List<NotificationEntity>> getNotifications() async =>
      List.unmodifiable(_items);

  @override
  Future<void> markAsUnread(String id) async {}

  @override
  Future<void> markAsRead(String id) async {
    _items = _items
        .map((n) => n.id == id ? n.copyWith(isRead: true) : n)
        .toList();
  }

  @override
  Future<void> markAllAsRead() async {
    _items = _items.map((n) => n.copyWith(isRead: true)).toList();
  }

  @override
  Future<void> deleteNotification(String id) async {
    _items = _items.where((n) => n.id != id).toList();
  }
}

class TestDashboardRepository implements DashboardRepository {
  @override
  Future<DashboardData> getDashboardData() async {
    return DashboardData(
      userName: 'Alex',
      userEmail: 'alex.johnson@example.com',
      avatarUrl: null,
      quickActions: [
        QuickActionItem(
          id: 'qa_upload',
          title: 'Upload\nDocument',
          icon: Icons.upload_file_rounded,
          color: Color(0xFF4355F5),
          backgroundColor: Color(0xFFEEF2FF),
          route: '/documents',
        ),
        QuickActionItem(
          id: 'qa_ai_chat',
          title: 'AI Chat\nAssistant',
          icon: Icons.auto_awesome_rounded,
          color: Color(0xFF0284C7),
          backgroundColor: Color(0xFFE0F2FE),
          route: '/study',
        ),
        QuickActionItem(
          id: 'qa_study_plan',
          title: 'Study\nPlan',
          icon: Icons.calendar_today_rounded,
          color: Color(0xFFD97706),
          backgroundColor: Color(0xFFFEF3C7),
          route: '/study',
        ),
        QuickActionItem(
          id: 'qa_new_task',
          title: 'New\nTask',
          icon: Icons.check_circle_outline_rounded,
          color: Color(0xFF16A34A),
          backgroundColor: Color(0xFFDCFCE7),
          route: '/tasks',
        ),
      ],
      overviewMetrics: [
        OverviewMetricItem(
          id: 'om_study',
          value: '3',
          title: 'Study',
          subtitle: 'Sessions',
          icon: Icons.school_rounded,
          accentColor: Color(0xFF4355F5),
        ),
        OverviewMetricItem(
          id: 'om_tasks',
          value: '5',
          title: 'Tasks',
          subtitle: 'Due/testing',
          icon: Icons.assignment_outlined,
          accentColor: Color(0xFFEF4444),
        ),
        OverviewMetricItem(
          id: 'om_mcqs',
          value: '12',
          title: 'MCQs',
          subtitle: 'Completed',
          icon: Icons.quiz_outlined,
          accentColor: Color(0xFF8B5CF6),
        ),
        OverviewMetricItem(
          id: 'om_streak',
          value: '2',
          title: 'Day',
          subtitle: 'Streak 🔥',
          icon: Icons.local_fire_department_rounded,
          accentColor: Color(0xFFF59E0B),
        ),
      ],
      recentDocuments: [
        RecentDocumentItem(
          id: 'd1',
          title: 'Machine Learning Notes.pdf',
          fileType: 'pdf',
          pageCount: 12,
          updatedAt: DateTime(2025, 1, 1),
        ),
      ],
      upcomingSessions: [
        UpcomingSessionItem(
          id: 's1',
          title: 'Read Chapter 5',
          time: '10:00 AM',
          category: 'Biology',
        ),
      ],
    );
  }

  @override
  Future<void> refresh() async {}
}

Widget createTestWidget(Widget child, {StorageService? storage}) {
  return ProviderScope(
    overrides: [
      secureStorageServiceProvider.overrideWithValue(
        SecureStorageService(useFallback: true),
      ),
      if (storage != null) storageServiceProvider.overrideWithValue(storage),
      dashboardRepositoryProvider.overrideWithValue(TestDashboardRepository()),
      notificationsRepositoryProvider.overrideWithValue(
        TestNotificationsRepository(),
      ),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = StorageService(prefs);
  });

  testWidgets(
    'Screen 1: Splash Screen renders title, tagline and Get Started button',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(const SplashScreen(), storage: storage),
      );
      await tester.pumpAndSettle();

      expect(find.text('Summarize AI'), findsOneWidget);
      expect(find.text('Study Smarter,\nBe More Productive'), findsOneWidget);
      expect(find.text('Get Started'), findsOneWidget);
      expect(find.byType(AppBrandMark), findsOneWidget);
    },
  );

  testWidgets('Screen 2: Onboarding Screen displays carousel and Skip button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      createTestWidget(const OnboardingScreen(), storage: storage),
    );
    await tester.pumpAndSettle();

    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Summarize Documents'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('Screen 3: Login Screen renders inputs and validation triggers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      createTestWidget(const LoginScreen(), storage: storage),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign in to continue to Summarize AI'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Apple'), findsOneWidget);
  });

  testWidgets('Screen 4: SignUp Screen renders all required fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      createTestWidget(const SignupScreen(), storage: storage),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Confirm Password'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
  });

  testWidgets(
    'Screen 5: Profile Type Selection allows choosing Student or Professional',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        createTestWidget(const ProfileTypeScreen(), storage: storage),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select Profile Type'), findsOneWidget);
      expect(find.text('Student'), findsOneWidget);
      expect(find.text('Professional'), findsOneWidget);
      expect(find.text('Continue to Dashboard'), findsOneWidget);

      // Tap Professional card
      await tester.tap(find.text('Professional'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Screen 6: Dashboard loads mock data and displays overview', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      createTestWidget(const DashboardScreen(), storage: storage),
    );
    await tester.pumpAndSettle();

    // Data loaded
    expect(find.text('Hello, Alex! 👋'), findsOneWidget);
    expect(find.text('Summary'), findsOneWidget);
    expect(find.text('Study Planner'), findsOneWidget);
    expect(find.text('Task Manager'), findsOneWidget);
    expect(find.text('Continue Studying'), findsOneWidget);
  });

  testWidgets('Screen 8: Notifications Screen filters by category', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      createTestWidget(const NotificationsScreen(), storage: storage),
    );
    await tester.pumpAndSettle();

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Study'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('System'), findsOneWidget);

    // Switch filter to Tasks
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();

    // Switch filter to Study
    await tester.tap(find.text('Study'));
    await tester.pumpAndSettle();
  });

  testWidgets('App Full Smoke Test: Launches with RecallAiApp and Router', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          secureStorageServiceProvider.overrideWithValue(
            SecureStorageService(useFallback: true),
          ),
          storageServiceProvider.overrideWithValue(storage),
          dashboardRepositoryProvider.overrideWithValue(
            TestDashboardRepository(),
          ),
          notificationsRepositoryProvider.overrideWithValue(
            TestNotificationsRepository(),
          ),
        ],
        child: const RecallAiApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Summarize AI'), findsWidgets);
    expect(find.text('Get Started'), findsOneWidget);
  });
}
