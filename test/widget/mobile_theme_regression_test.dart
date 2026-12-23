import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/theme/app_colors.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/widgets/app_error_view.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/core/widgets/app_card.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';
import 'package:summarizeai/features/authentication/presentation/providers/auth_provider.dart';
import 'package:summarizeai/features/dashboard/domain/entities/dashboard_entities.dart';
import 'package:summarizeai/features/dashboard/presentation/providers/dashboard_provider.dart';
import 'package:summarizeai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:summarizeai/features/navigation/presentation/widgets/app_bottom_nav.dart';
import 'package:summarizeai/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/domain/models/review_event_model.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/revision_calendar_screen.dart';
import 'package:summarizeai/shared/providers/theme_provider.dart';

class _TestDashboard extends DashboardNotifier {
  @override
  Future<DashboardData> build() async => const DashboardData(
    userName: 'Alex',
    userEmail: '',
    quickActions: [],
    overviewMetrics: [],
    recentDocuments: [],
    upcomingSessions: [],
  );
}

class _SignedOut extends AuthNotifier {
  @override
  Future<UserEntity?> build() async => null;
}

void main() {
  test('dark and system appearances survive a new theme controller', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService(await SharedPreferences.getInstance());
    final controller = ThemeModeNotifier(storage);
    addTearDown(controller.dispose);
    expect(controller.label, 'Light theme active');

    for (final (mode, label) in [
      (ThemeMode.dark, 'Dark theme active'),
      (ThemeMode.system, 'System default active'),
      (ThemeMode.light, 'Light theme active'),
    ]) {
      controller.setThemeMode(mode, syncRemote: false);
      final reopened = ThemeModeNotifier(storage);
      expect(reopened.label, label);
      reopened.dispose();
    }
  });

  testWidgets('theme switching preserves input and updates shared controls', (
    tester,
  ) async {
    final appearance = ValueNotifier(ThemeMode.light);
    final input = TextEditingController();
    var saves = 0;
    addTearDown(appearance.dispose);
    addTearDown(input.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: appearance,
        builder: (_, mode, child) => MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
          home: child,
        ),
        child: Scaffold(
          body: AppCard(
            child: Column(
              children: [
                TextField(controller: input),
                AppButton.secondary(label: 'Save', onPressed: () => saves++),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Keep this draft');
    appearance.value = ThemeMode.dark;
    await tester.pumpAndSettle();
    final decorated = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(AppCard),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Container && widget.decoration is BoxDecoration,
            ),
          )
          .first,
    );
    expect(
      (decorated.decoration as BoxDecoration).color,
      AppColors.darkSurface,
    );
    expect(
      tester.widget<Text>(find.text('Save')).style?.color,
      AppColors.darkPrimary,
    );
    expect(input.text, 'Keep this draft');
    await tester.tap(find.text('Save'));
    expect(saves, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark Dashboard uses readable text and matching surfaces', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dashboardDataProvider.overrideWith(_TestDashboard.new),
          authNotifierProvider.overrideWith(_SignedOut.new),
          unreadNotificationsCountProvider.overrideWithValue(0),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: const DashboardScreen(),
            bottomNavigationBar: AppBottomNav(currentIndex: 0, onTap: (_) {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in ['Summarize AI', 'Quick Actions', 'Summary']) {
      expect(
        tester.widget<Text>(find.text(label)).style?.color,
        AppColors.darkTextPrimary,
      );
    }
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).gradient ==
                AppColors.darkHeroGradient,
      ),
      findsOneWidget,
    );
    final nav = tester.element(find.byType(NavigationBar));
    expect(NavigationBarTheme.of(nav).backgroundColor, AppColors.darkSurface);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('compact controls allow large labels in ${brightness.name}', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: brightness == Brightness.dark
              ? AppTheme.darkTheme
              : AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Scaffold(
              body: Column(
                children: [
                  AppButton(label: 'Continue', onPressed: () {}, height: 44),
                  AppButton.secondary(
                    label: 'Save',
                    onPressed: () {},
                    height: 44,
                  ),
                  AppButton.outline(
                    label: 'Cancel',
                    onPressed: () {},
                    height: 44,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      for (final caption in ['Continue', 'Save', 'Cancel']) {
        final label = find.text(caption);
        final text = tester.widget<Text>(label);
        final painter = TextPainter(
          text: TextSpan(text: caption, style: text.style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(tester.element(label)),
        )..layout();
        expect(
          tester.getSize(label).height,
          greaterThanOrEqualTo(painter.height),
        );
        painter.dispose();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'retry text fits at increased text size in ${brightness.name}',
      (tester) async {
        var retries = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: brightness == Brightness.dark
                ? AppTheme.darkTheme
                : AppTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
              child: Scaffold(
                body: AppErrorView(
                  message: 'Check your connection and try again.',
                  onRetry: () => retries++,
                ),
              ),
            ),
          ),
        );
        final label = find.text('Try Again');
        final text = tester.widget<Text>(label);
        final painter = TextPainter(
          text: TextSpan(text: text.data, style: text.style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(tester.element(label)),
        )..layout();
        addTearDown(painter.dispose);

        expect(
          tester.getSize(label).height,
          greaterThanOrEqualTo(painter.height),
        );
        expect(
          tester
              .getRect(find.byType(ElevatedButton))
              .contains(tester.getBottomLeft(label)),
          isTrue,
        );
        await tester.tap(label);
        expect(retries, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Study Planner retries a failed load when the app resumes', (
    tester,
  ) async {
    var loads = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          calendarEventsProvider.overrideWith((ref) async {
            if (++loads == 1) throw Exception('Offline');
            return [];
          }),
        ],
        child: const MaterialApp(home: RevisionCalendarScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Study Planner unavailable'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(loads, 2);
    expect(find.text('No study plans yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Study Planner keeps its loaded schedule during failed resume', (
    tester,
  ) async {
    var loads = 0;
    final now = DateTime.now();
    final event = ReviewEventModel(
      id: 'event',
      planId: 'plan',
      documentId: 'source',
      documentTitle: 'Saved study material',
      mode: LearningMode.summary,
      scheduledDateTime: now,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authNotifierProvider.overrideWith(_SignedOut.new),
          calendarEventsProvider.overrideWith((ref) async {
            if (++loads == 2) throw Exception('Offline');
            return [event];
          }),
        ],
        child: const MaterialApp(home: RevisionCalendarScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Saved study material'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Saved study material'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(loads, 3);
    expect(find.text('Saved study material'), findsOneWidget);
  });
}
