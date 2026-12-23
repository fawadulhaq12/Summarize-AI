import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/review_event_model.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/revision_calendar_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_quiz_sessions_screen.dart';

void main() {
  testWidgets('calendar refresh feedback cannot appear in the wizard', (
    tester,
  ) async {
    final state = StateProvider<AsyncValue<List<ReviewEventModel>>>(
      (_) => const AsyncData([]),
    );
    final container = ProviderContainer(
      overrides: [
        syncedStudyEventsProvider.overrideWith((ref) => ref.watch(state)),
      ],
    );
    addTearDown(container.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const RevisionCalendarScreen()),
        GoRoute(
          path: '/setup',
          name: 'study-plan-setup',
          builder: (_, _) => const Scaffold(body: Text('Add study material')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    void interrupt() => container.read(state.notifier).state = AsyncError(
      const StudyPlanRequestException('Connection interrupted.'),
      StackTrace.current,
    );
    final banner = find.text('Schedule couldn’t refresh');
    interrupt();
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    await tester.tap(find.text('Create Study Plan'));
    await tester.pumpAndSettle();
    expect(find.text('Add study material'), findsOneWidget);
    interrupt();
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
    router.pop();
    await tester.pumpAndSettle();
    container.read(state.notifier).state = const AsyncData([]);
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
  });

  for (final width in [320.0, 360.0, 390.0, 430.0]) {
    testWidgets('preparation state and actions fit at $width logical pixels', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 820);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final now = DateTime.now();
      final events = [
        for (final (id, name, state, code) in [
          ('a', 'Course notes in progress', 'preparing', null),
          ('b', 'Course notes requiring adjustments', 'failed', 422),
          ('c', 'Course notes with an interrupted connection', 'failed', 503),
        ])
          ReviewEventModel(
            id: id,
            planId: id,
            documentId: id,
            documentTitle: name,
            mode: LearningMode.summary,
            scheduledDateTime: DateTime(now.year, now.month, now.day, 10),
            contentState: state,
            contentErrorCode: code,
          ),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            calendarEventsProvider.overrideWith((ref) async => events),
          ],
          child: MaterialApp(
            theme: width <= 360 ? AppTheme.darkTheme : AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.4)),
              child: child!,
            ),
            home: const RevisionCalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Preparing content'), findsOneWidget);
      expect(find.text('Active'), findsNothing);
      final list = find.byType(Scrollable).last;
      final edit = find.text('Edit content');
      await tester.scrollUntilVisible(edit, 120, scrollable: list);
      expect(edit, findsOneWidget);
      final retry = find.text('Retry');
      await tester.scrollUntilVisible(retry, 160, scrollable: list);
      expect(retry, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'groups sessions by plan, deduplicates, separates session cancel from plan delete, and supports dark mode',
    (tester) async {
      final now = DateTime.now();
      final t1 = DateTime(now.year, now.month, now.day, 10, 0);
      final t2 = DateTime(now.year, now.month, now.day, 14, 30);

      final events = [
        ReviewEventModel(
          id: 's-1',
          sessionId: 's-1',
          planId: 'plan-1',
          documentId: 'doc-1',
          documentTitle: 'Operating Systems Lecture.pdf',
          mode: LearningMode.quiz,
          scheduledDateTime: t1,
          status: ReviewSessionStatus.completed,
          preview: 'Scheduling basics',
        ),
        ReviewEventModel(
          id: 's-2',
          sessionId: 's-2',
          planId: 'plan-1',
          documentId: 'doc-1',
          documentTitle: 'Operating Systems Lecture.pdf',
          mode: LearningMode.quiz,
          scheduledDateTime: t2,
          status: ReviewSessionStatus.scheduled,
          preview: 'Deadlocks review',
        ),
        // Duplicate of s-2 should be ignored
        ReviewEventModel(
          id: 's-2',
          sessionId: 's-2',
          planId: 'plan-1',
          documentId: 'doc-1',
          documentTitle: 'Operating Systems Lecture.pdf',
          mode: LearningMode.quiz,
          scheduledDateTime: t2,
          status: ReviewSessionStatus.scheduled,
          preview: 'Deadlocks review',
        ),
      ];

      final requests = <String>[];
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add('${options.method} ${options.path}');
            handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: {}),
            );
          },
        ),
      );
      final repo = ApiStudyPlanRepository(DioClient(dio: dio));
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const RevisionCalendarScreen(),
            routes: [
              GoRoute(
                path: 'sessions/:planId',
                name: 'studyQuizSessions',
                builder: (_, state) => StudyQuizSessionsScreen(
                  planId: state.pathParameters['planId']!,
                ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyPlanApiProvider.overrideWithValue(repo),
            calendarEventsProvider.overrideWith((ref) async => events),
          ],
          child: MaterialApp.router(
            theme: AppTheme.darkTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Single grouped card with document title shown once, not repeated
      expect(find.text('Operating Systems Lecture.pdf'), findsOneWidget);
      expect(find.text('1 of 2 answered'), findsOneWidget);
      expect(find.text('2 sessions'), findsOneWidget);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('10:00 AM'), findsNothing);
      expect(find.text('2:30 PM'), findsNothing);
      await tester.tap(find.text('2 sessions'));
      await tester.pumpAndSettle();
      expect(find.text('Study sessions'), findsOneWidget);
      expect(find.text('10:00 AM'), findsOneWidget);
      expect(find.text('2:30 PM'), findsOneWidget);
      // No fabricated end-time range
      expect(find.textContaining('–'), findsNothing);

      // Cancel single session (must call DELETE /sessions/s-2, NOT PATCH status deleted)
      await tester.tap(find.byTooltip('Expand session').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel session'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel session').last);
      await tester.pumpAndSettle();

      expect(requests, ['DELETE /study-plans/plan-1/sessions/s-2']);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('10:00 AM'), findsNothing);

      // Delete entire plan calls PATCH /status
      await tester.tap(find.byTooltip('Plan options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete entire plan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete plan'));
      await tester.pumpAndSettle();

      expect(requests.last, 'PATCH /study-plans/plan-1/status');
      expect(tester.takeException(), isNull);
    },
  );
}
