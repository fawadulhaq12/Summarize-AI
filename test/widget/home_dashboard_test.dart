import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/widgets/profile_avatar.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';
import 'package:summarizeai/features/authentication/presentation/providers/auth_provider.dart';
import 'package:summarizeai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:summarizeai/features/dashboard/presentation/widgets/learning_hero_card.dart';
import 'package:summarizeai/features/dashboard/presentation/widgets/primary_feature_card.dart';
import 'package:summarizeai/features/notifications/presentation/providers/notifications_provider.dart';
import 'package:summarizeai/features/study_plan/domain/models/review_event_model.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';

class _HomeUser extends AuthNotifier {
  @override
  Future<UserEntity?> build() async => UserEntity(
    id: 'owner',
    fullName: 'Alex Rivera',
    email: 'alex@example.com',
    createdAt: DateTime(2025),
  );

  Future<void> changeAvatar(String? url) async {
    final user = (await build())!;
    state = AsyncData(
      UserEntity(
        id: user.id,
        fullName: user.fullName,
        email: user.email,
        createdAt: user.createdAt,
        avatarUrl: url,
      ),
    );
  }
}

const _avatarImage =
    'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final dark in [false, true]) {
    testWidgets(
      'Home keeps the approved sections and live data in ${dark ? 'dark' : 'light'} mode',
      (tester) async {
        tester.view.physicalSize = Size(dark ? 430 : 320, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        var now = DateTime(2026, 5, 7, 11, 59, 59);
        final badge = StateProvider((ref) => 2);
        ReviewEventModel session(
          String id,
          LearningMode mode,
          DateTime at, {
          String planId = 'plan',
          String title = 'Biology lecture',
          ReviewSessionStatus status = ReviewSessionStatus.scheduled,
        }) => ReviewEventModel(
          id: id,
          sessionId: id,
          planId: planId,
          documentId: 'doc',
          documentTitle: title,
          mode: mode,
          scheduledDateTime: at,
          status: status,
        );
        final first = session(
          'next',
          LearningMode.quiz,
          now.add(const Duration(hours: 1)),
        );
        final items = [
          ...LearningMode.values.map(
            (mode) => session(
              mode.name,
              mode,
              now.subtract(const Duration(minutes: 10)),
            ),
          ),
          first,
          first,
          session(
            'previous',
            LearningMode.summary,
            now.subtract(const Duration(days: 1)),
            planId: 'old',
            title: 'Yesterday’s lecture',
            status: ReviewSessionStatus.cancelled,
          ),
        ];
        final container = ProviderContainer(
          overrides: [
            homeClockProvider.overrideWithValue(() => now),
            authNotifierProvider.overrideWith(_HomeUser.new),
            calendarEventsProvider.overrideWith((ref) async => items),
            unreadNotificationsCountProvider.overrideWith(
              (ref) => ref.watch(badge),
            ),
          ],
        );
        addTearDown(container.dispose);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: const TextScaler.linear(1.35)),
                child: child!,
              ),
              home: const DashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Good Morning,'), findsOneWidget);
        expect(find.text('Hello, Alex! 👋'), findsOneWidget);
        expect(find.text('AR'), findsOneWidget);
        expect(find.byTooltip('Notifications (2 unread)'), findsOneWidget);
        expect(find.text('Biology lecture'), findsOneWidget);
        expect(find.text('Yesterday’s lecture'), findsNothing);
        expect(find.text('0%'), findsOneWidget);
        expect(find.text('Smart Learning'), findsOneWidget);
        expect(find.text('Ready to make today productive?'), findsOneWidget);
        expect(find.text('Explore'), findsOneWidget);
        expect(find.text('Continue Studying'), findsOneWidget);
        expect(find.text('Next Study Session'), findsNothing);
        expect(find.textContaining('streak'), findsNothing);

        for (final tooltip in ['Profile', 'Notifications (2 unread)']) {
          final button = find.byWidgetPredicate(
            (widget) => widget is IconButton && widget.tooltip == tooltip,
          );
          expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
        }
        final cards = find.byType(PrimaryFeatureCard);
        expect(cards, findsNWidgets(3));
        for (var index = 1; index < 3; index++) {
          expect(tester.getSize(cards.at(index)), tester.getSize(cards.first));
        }

        final auth = container.read(authNotifierProvider.notifier) as _HomeUser;
        await auth.changeAvatar(_avatarImage);
        await tester.pumpAndSettle();
        expect(
          tester.widget<ProfileAvatar>(find.byType(ProfileAvatar)).url,
          _avatarImage,
        );
        expect(find.text('AR'), findsNothing);
        await auth.changeAvatar(null);
        await tester.pumpAndSettle();
        expect(find.text('AR'), findsOneWidget);

        for (final (index, mode) in LearningMode.values.indexed) {
          final progress = container.read(
            confirmedStudyCompletionsProvider('owner').notifier,
          );
          progress.state = {...progress.state, 'plan/${mode.name}'};
          await tester.pump();
          expect(find.text('${(index + 1) * 20}%'), findsOneWidget);
        }
        container.read(badge.notifier).state = 0;
        now = DateTime(2026, 5, 7, 12);
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Good Afternoon,'), findsOneWidget);
        expect(find.byTooltip('Notifications'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Hero keeps the requested copy and responsive illustration', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var explorePresses = 0;

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      for (final width in [320.0, 360.0, 390.0, 430.0]) {
        for (final scale in [1.0, 1.6]) {
          tester.view.physicalSize = Size(width, 720);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: LearningHeroCard(
                      onCtaPressed: () => explorePresses++,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final heading = find.text('Learn Smarter\nAchieve More.');
          final illustration = find.byType(Image);
          expect(heading, findsOneWidget);
          expect(
            find.text('Your smart study assistant\nfor every subject.'),
            findsOneWidget,
          );
          expect(find.text('Smart Learning'), findsOneWidget);
          expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
          expect(illustration, findsOneWidget);
          final heroBounds = tester.getRect(find.byType(LearningHeroCard));
          final artworkBounds = tester.getRect(illustration);
          expect(artworkBounds.right, closeTo(heroBounds.right - 21, 1));
          expect(heroBounds.contains(artworkBounds.center), isTrue);
          expect(tester.takeException(), isNull);
        }
      }
    }

    await tester.tap(find.text('Explore'));
    expect(explorePresses, 1);
  });

  testWidgets(
    'avatar displays a photo and then initials when its URL is cleared',
    (tester) async {
      Future<void> render(String? url) => tester.pumpWidget(
        MaterialApp(
          home: ProfileAvatar(name: 'Alex Rivera', url: url, size: 36),
        ),
      );
      await render(_avatarImage);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('AR'), findsNothing);

      await render(null);
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNothing);
      expect(find.text('AR'), findsOneWidget);
    },
  );

  testWidgets('Home opens Continue Studying, Explore and quick actions', (
    tester,
  ) async {
    final now = DateTime(2026, 7, 15, 10);
    final at = now.add(const Duration(days: 1));
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const DashboardScreen()),
        GoRoute(
          path: '/summary',
          name: RouteNames.summarize,
          builder: (_, _) => const Text('Summary screen'),
        ),
        GoRoute(
          path: '/study',
          name: RouteNames.study,
          builder: (_, _) => const Text('Planner screen'),
        ),
        GoRoute(
          path: '/tasks',
          name: RouteNames.tasks,
          builder: (_, _) => const Text('Tasks screen'),
        ),
        GoRoute(
          path: '/plans/:planId/sessions/:sessionId',
          name: 'studySession',
          builder: (_, state) => Text(
            'Session ${state.pathParameters['planId']}/${state.pathParameters['sessionId']}',
          ),
        ),
      ],
    );
    final container = ProviderContainer(
      overrides: [
        homeClockProvider.overrideWithValue(() => now),
        authNotifierProvider.overrideWith(_HomeUser.new),
        calendarEventsProvider.overrideWith(
          (ref) async => [
            ReviewEventModel(
              id: 'session',
              planId: 'plan',
              documentId: 'document',
              documentTitle: 'Biology',
              mode: LearningMode.flashcards,
              scheduledDateTime: at,
            ),
          ],
        ),
        unreadNotificationsCountProvider.overrideWithValue(0),
      ],
    );
    addTearDown(router.dispose);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    for (final (label, target) in [
      ('Biology', 'Session plan/session'),
      ('Explore', 'Summary screen'),
      ('Summary', 'Summary screen'),
      ('Study Planner', 'Planner screen'),
      ('Task Manager', 'Tasks screen'),
      ('View All', 'Planner screen'),
    ]) {
      final action = find.text(label);
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.text(target), findsOneWidget);
      router.go('/');
      await tester.pumpAndSettle();
    }
  });
}
