import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/features/authentication/presentation/screens/login_screen.dart';
import 'package:summarizeai/features/authentication/presentation/screens/signup_screen.dart';
import 'package:summarizeai/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:summarizeai/features/dashboard/domain/repositories/dashboard_repository.dart';
import 'package:summarizeai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:summarizeai/features/notifications/domain/entities/notification_entity.dart';
import 'package:summarizeai/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:summarizeai/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:summarizeai/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:summarizeai/features/onboarding/presentation/screens/splash_screen.dart';
import 'package:summarizeai/features/profile/presentation/screens/profile_type_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

class MockResponsiveNotificationsRepo implements NotificationsRepository {
  @override
  Future<List<NotificationEntity>> getNotifications() async => [
    NotificationEntity(
      id: 'n1',
      title: 'Study Reminder: Machine Learning',
      message: 'Time for your review session.',
      type: NotificationType.study,
      timestamp: DateTime(2025, 1, 1),
      isRead: false,
    ),
  ];

  @override
  Future<void> markAsUnread(String id) async {}

  @override
  Future<void> markAsRead(String id) async {}

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> deleteNotification(String id) async {}
}

class MockResponsiveDashboardRepo implements DashboardRepository {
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

  Widget wrapScreen(Widget screen) {
    return ProviderScope(
      overrides: [
        secureStorageServiceProvider.overrideWithValue(
          SecureStorageService(useFallback: true),
        ),
        storageServiceProvider.overrideWithValue(storage),
        dashboardRepositoryProvider.overrideWithValue(
          MockResponsiveDashboardRepo(),
        ),
        notificationsRepositoryProvider.overrideWithValue(
          MockResponsiveNotificationsRepo(),
        ),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: screen),
    );
  }

  final sizes = [
    const Size(360, 640), // Small Android
    const Size(390, 844), // Modern iPhone
    const Size(768, 1024), // Tablet / iPad
    const Size(1440, 900), // Desktop Web
  ];

  for (final size in sizes) {
    final sizeName = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets(
      'Responsive check on $sizeName: SplashScreen renders without overflow',
      (tester) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapScreen(const SplashScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Summarize AI'), findsWidgets);
      },
    );

    testWidgets(
      'Responsive check on $sizeName: OnboardingScreen renders without overflow',
      (tester) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapScreen(const OnboardingScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Summarize Documents'), findsOneWidget);
      },
    );

    testWidgets(
      'Responsive check on $sizeName: LoginScreen renders without overflow',
      (tester) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapScreen(const LoginScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Welcome Back'), findsOneWidget);
      },
    );

    testWidgets(
      'Responsive check on $sizeName: SignupScreen renders without overflow',
      (tester) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapScreen(const SignupScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Create Account'), findsOneWidget);
      },
    );

    testWidgets(
      'Responsive check on $sizeName: ProfileTypeScreen renders without overflow',
      (tester) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapScreen(const ProfileTypeScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Select Profile Type'), findsOneWidget);
      },
    );

    testWidgets(
      'Responsive check on $sizeName: DashboardScreen renders without overflow',
      (tester) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapScreen(const DashboardScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Summary'), findsOneWidget);
      },
    );

    testWidgets(
      'Responsive check on $sizeName: NotificationsScreen renders without overflow',
      (tester) async {
        tester.view.physicalSize = size * 2.0;
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        await tester.pumpWidget(wrapScreen(const NotificationsScreen()));
        await tester.pumpAndSettle();
        expect(find.text('Notifications'), findsOneWidget);
      },
    );
  }
}
