import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/app.dart';
import 'package:summarizeai/core/constants/app_constants.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:summarizeai/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:summarizeai/features/notifications/domain/entities/notification_entity.dart';
import 'package:summarizeai/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

class MockTestNotificationsRepo implements NotificationsRepository {
  List<NotificationEntity> _items = [
    NotificationEntity(
      id: 'n1',
      title: 'Study Reminder: Machine Learning',
      message: 'Time for your scheduled review session.',
      type: NotificationType.study,
      timestamp: DateTime(2025, 1, 1),
      isRead: false,
    ),
    NotificationEntity(
      id: 'n2',
      title: 'Task Due Soon',
      message: 'Biology Chapter 5 summary review.',
      type: NotificationType.task,
      timestamp: DateTime(2025, 1, 1),
      isRead: false,
    ),
    NotificationEntity(
      id: 'n3',
      title: 'System Notice',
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

class MockTestDashboardRepo implements DashboardRepository {
  @override
  Future<DashboardData> getDashboardData() async {
    return DashboardData(
      userName: 'Alex',
      userEmail: 'alex.johnson@example.com',
      avatarUrl: null,
      quickActions: const [
        QuickActionItem(
          id: 'qa_upload',
          title: 'Upload\nDocument',
          icon: Icons.upload_file_rounded,
          color: Color(0xFF4355F5),
          backgroundColor: Color(0xFFEEF2FF),
          route: '/documents',
        ),
      ],
      overviewMetrics: const [
        OverviewMetricItem(
          id: 'om_study',
          value: '3',
          title: 'Study',
          subtitle: 'Sessions',
          icon: Icons.school_rounded,
          accentColor: Color(0xFF4355F5),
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
      upcomingSessions: const [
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

void main() {
  late StorageService storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = StorageService(prefs);
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        dashboardRepositoryProvider.overrideWithValue(MockTestDashboardRepo()),
        notificationsRepositoryProvider.overrideWithValue(
          MockTestNotificationsRepo(),
        ),
      ],
      child: const RecallAiApp(),
    );
  }

  testWidgets(
    'Navigation Flow: Splash -> Onboarding -> Login -> Signup -> Home',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // 1. Splash Screen
      expect(find.text('RecallAI'), findsWidgets);
      final getStartedButton = find.text('Get Started');
      expect(getStartedButton, findsOneWidget);

      // Tap Get Started -> Navigates to Onboarding
      await tester.tap(getStartedButton);
      await tester.pumpAndSettle();

      // 2. Onboarding Screen
      expect(find.text('Summarize Documents'), findsOneWidget);
      final skipButton = find.text('Skip');
      expect(skipButton, findsOneWidget);

      // Tap Skip -> Navigates to Login
      await tester.tap(skipButton);
      await tester.pumpAndSettle();

      // 3. Login Screen
      expect(find.text('Welcome Back'), findsOneWidget);
      final signUpLink = find.text('Sign Up');
      expect(signUpLink, findsOneWidget);

      // Tap Sign Up link -> Navigates to Signup
      await tester.tap(signUpLink);
      await tester.pumpAndSettle();

      // 4. Signup Screen
      expect(find.text('Create Account'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your name'),
        'Jordan Lee',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your email'),
        'jordan@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Create a password'),
        'secret123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm your password'),
        'secret123',
      );

      // Agree to terms
      final checkbox = find.byType(Checkbox);
      expect(checkbox, findsOneWidget);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();

      // Submit Sign Up
      final submitSignUp = find.widgetWithText(ElevatedButton, 'Sign Up');
      await tester.tap(submitSignUp);
      await tester.pumpAndSettle();

      // 5. Home Dashboard (Direct routing for students, profile type screen removed)
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Study Planner'), findsOneWidget);
      expect(find.text('Task Manager'), findsOneWidget);

      // 7. Drawer Navigation
      final menuButton = find.byIcon(Icons.menu_rounded);
      if (menuButton.evaluate().isNotEmpty) {
        await tester.tap(menuButton);
        await tester.pumpAndSettle();

        // Drawer is open
        expect(find.text('Documents'), findsWidgets);
        expect(find.text('Study'), findsWidgets);
        expect(find.text('Analytics'), findsOneWidget);
        expect(find.text('Notifications'), findsWidgets);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Smart Recall'), findsNothing);
        expect(find.text('Plagiarism Checker'), findsNothing);

        // Tap Documents in Drawer
        await tester.tap(find.text('Documents').last);
        await tester.pumpAndSettle();

        // Documents Screen should be visible
        expect(find.text('My Documents'), findsOneWidget);
      }
    },
  );

  testWidgets('Bottom Navigation Tab Switching preserves branch state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    // Set initial state as completed onboarding & logged in student
    await storage.setBool(AppConstants.keyOnboardingComplete, true);
    await storage.setString(
      AppConstants.keyUserData,
      '{"id":"u1","fullName":"Jordan Lee","email":"jordan@example.com","profileType":"student"}',
    );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // We are on Home Dashboard
    expect(find.text('Summary'), findsOneWidget);

    // Tap Library Tab (index 1)
    final libraryTab = find.byIcon(Icons.folder_outlined);
    expect(libraryTab, findsOneWidget);
    await tester.tap(libraryTab);
    await tester.pumpAndSettle();
    expect(find.text('My Documents'), findsOneWidget);

    // Tap Planner Tab (index 2)
    final plannerTab = find.byIcon(Icons.calendar_month_outlined);
    expect(plannerTab, findsOneWidget);
    await tester.tap(plannerTab);
    await tester.pumpAndSettle();
    expect(find.text('Study Planner'), findsOneWidget);

    // Tap Tasks Tab (index 3)
    final tasksTab = find.byIcon(Icons.check_box_outlined);
    expect(tasksTab, findsOneWidget);
    await tester.tap(tasksTab);
    await tester.pumpAndSettle();
    expect(find.text('Daily Tasks'), findsOneWidget);

    // Tap Profile Tab (index 4)
    final profileTab = find.byIcon(Icons.person_outline_rounded);
    expect(profileTab, findsOneWidget);
    await tester.tap(profileTab);
    await tester.pumpAndSettle();
    expect(find.text('Jordan Lee'), findsWidgets);

    // Switch back to Home Tab (index 0)
    final homeTab = find.text('Home');
    expect(homeTab, findsWidgets);
    await tester.tap(homeTab.first);
    await tester.pumpAndSettle();
    expect(find.text('Summary'), findsOneWidget);
  });
}
