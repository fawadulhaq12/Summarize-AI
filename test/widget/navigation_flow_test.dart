import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/app.dart';
import 'package:summarizeai/core/constants/app_constants.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:summarizeai/features/authentication/data/models/user_model.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';
import 'package:summarizeai/features/authentication/domain/repositories/auth_repository.dart';
import 'package:summarizeai/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:summarizeai/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:summarizeai/features/notifications/domain/entities/notification_entity.dart';
import 'package:summarizeai/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

class _NavigationAuth extends Fake implements AuthRepository {
  _NavigationAuth(StorageService storage)
    : local = AuthLocalDataSourceImpl(storage);
  final AuthLocalDataSourceImpl local;
  String? registeredName, registeredEmail, registeredPassword;

  @override
  bool get isRegistering => false;
  @override
  bool get isPasswordRecovery => false;
  @override
  Future<UserEntity?> getCurrentUser() => local.getUser();
  @override
  Future<bool> isOnboardingCompleted() => local.isOnboardingCompleted();
  @override
  Future<void> setOnboardingCompleted(bool value) =>
      local.setOnboardingCompleted(value);
  @override
  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    registeredName = fullName;
    registeredEmail = email;
    registeredPassword = password;
  }

  @override
  Future<UserEntity> login({
    required String email,
    required String password,
  }) async {
    if (email != registeredEmail || password != registeredPassword)
      throw StateError(
        'The submitted credentials do not match the registration',
      );
    final user = UserModel(
      id: 'u1',
      email: email,
      fullName: registeredName!,
      profileType: ProfileType.student,
      createdAt: DateTime(2025),
    );
    await local.saveUser(user);
    return user;
  }

  @override
  Future<Map<String, bool>> getAvailableOAuthProviders() async => {};
}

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
        secureStorageServiceProvider.overrideWithValue(
          SecureStorageService(useFallback: true),
        ),
        authRepositoryProvider.overrideWithValue(_NavigationAuth(storage)),
        dashboardRepositoryProvider.overrideWithValue(MockTestDashboardRepo()),
        notificationsRepositoryProvider.overrideWithValue(
          MockTestNotificationsRepo(),
        ),
      ],
      child: const RecallAiApp(),
    );
  }

  testWidgets('Navigation Flow: Splash -> Onboarding -> Login -> Signup -> Home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    // 1. Splash Screen
    expect(find.text('Summarize AI'), findsWidgets);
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

    // Registration returns to sign-in, and valid credentials establish the session.
    expect(find.text('Welcome Back'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter your email'),
      'jordan@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Enter your password'),
      'secret123',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();
    // 5. Home Dashboard (Direct routing for students, profile type screen removed)
    expect(find.text('Summary'), findsOneWidget);
    expect(find.text('Study Planner'), findsOneWidget);
    expect(find.text('Task Manager'), findsOneWidget);

    // 7. Verify Drawer hamburger menu is removed
    final menuButton = find.byIcon(Icons.menu_rounded);
    expect(menuButton, findsNothing);
  });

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
    // Verifies dynamic first name greeting
    expect(find.text('Hello, Jordan! 👋'), findsOneWidget);

    // Verify 4 tabs exist with exact labels in exact order: Home, Study, Tasks, Library
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Study'), findsOneWidget);
    expect(find.text('Tasks'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);

    // Tap Study Tab (index 1)
    final studyTab = find.byIcon(Icons.school_outlined);
    expect(studyTab, findsOneWidget);
    await tester.tap(studyTab);
    await tester.pumpAndSettle();
    expect(find.text('Study Planner'), findsOneWidget);

    // Tap Tasks Tab (index 2)
    final tasksTab = find.byIcon(Icons.check_box_outlined);
    expect(tasksTab, findsOneWidget);
    await tester.tap(tasksTab);
    await tester.pumpAndSettle();
    expect(find.text('Daily Tasks'), findsOneWidget);

    // Tap Library Tab (index 3)
    final libraryTab = find.byIcon(Icons.folder_outlined);
    expect(libraryTab, findsOneWidget);
    await tester.tap(libraryTab);
    await tester.pumpAndSettle();
    expect(find.text('My Documents'), findsOneWidget);

    // Verify tab icons state
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    expect(find.byIcon(Icons.school_outlined), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outlined), findsOneWidget);
    expect(find.byIcon(Icons.folder_rounded), findsOneWidget); // active
    expect(find.byIcon(Icons.person_outline_rounded), findsNothing);

    // Switch back to Home Tab (index 0)
    final homeTab = find.text('Home');
    expect(homeTab, findsWidgets);
    await tester.tap(homeTab.first);
    await tester.pumpAndSettle();
    expect(find.text('Summary'), findsOneWidget);

    // Tap Profile Avatar on Home Dashboard header to navigate to standalone Profile Screen
    final profileAvatar = find.byTooltip('Profile');
    expect(profileAvatar, findsOneWidget);
    await tester.tap(profileAvatar);
    await tester.pumpAndSettle();
    expect(find.text('Jordan Lee'), findsWidgets);
    expect(find.text('PERSONAL INFORMATION'), findsOneWidget);

    // Tap Settings gear on Profile screen to navigate to Settings Screen
    final settingsGear = find.byTooltip('Settings');
    expect(settingsGear, findsOneWidget);
    await tester.tap(settingsGear);
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsWidgets);

    // Go back to Profile
    final settingsBackBtn = find.byTooltip('Back');
    expect(settingsBackBtn, findsOneWidget);
    await tester.tap(settingsBackBtn);
    await tester.pumpAndSettle();
    expect(find.text('PERSONAL INFORMATION'), findsOneWidget);

    // Verify Profile back button pops back to Home Dashboard
    final profileBackBtn = find.byTooltip('Back');
    expect(profileBackBtn, findsOneWidget);
    await tester.tap(profileBackBtn);
    await tester.pumpAndSettle();
    expect(find.text('Summary'), findsOneWidget);
  });

  testWidgets(
    'Home Dashboard renders cleanly without overflow at 360px and 412px widths',
    (tester) async {
      // 360px width test (compact screen)
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await storage.setBool(AppConstants.keyOnboardingComplete, true);
      await storage.setString(
        AppConstants.keyUserData,
        '{"id":"u1","fullName":"Fawad Ul Haq","email":"fawad@example.com","profileType":"student"}',
      );

      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      // Verify dynamic name greeting on compact screen
      expect(find.text('Hello, Fawad! 👋'), findsOneWidget);
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Study Planner'), findsOneWidget);
      expect(find.text('Task Manager'), findsOneWidget);
      expect(find.text('Continue Studying'), findsOneWidget);

      // Verify 4 bottom navigation tabs are visible
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Study'), findsOneWidget);
      expect(find.text('Tasks'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);

      // 412px width test (standard modern mobile)
      tester.view.physicalSize = const Size(412, 915);
      await tester.pumpAndSettle();

      expect(find.text('Hello, Fawad! 👋'), findsOneWidget);
      expect(find.text('Summary'), findsOneWidget);
      expect(find.text('Study Planner'), findsOneWidget);
      expect(find.text('Task Manager'), findsOneWidget);
    },
  );
}
