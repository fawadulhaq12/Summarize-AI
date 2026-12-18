import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_reminders.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

void main() {
  testWidgets('Step 7 uses server progress and retries the same submission', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(StudyReminders.channel, (_) async => 'UTC');
    addTearDown(() => messenger.setMockMethodCallHandler(StudyReminders.channel, null));
    SharedPreferences.setMockInitialValues({});
    final storage = (await tester.runAsync(StorageService.init))!;
    final submissions = <Map>[];
    final dio = Dio();
    final repository = ApiStudyPlanRepository(DioClient(dio: dio));
    RequestInterceptorHandler? poll;
    RequestOptions? pollRequest;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
      final path = request.path;
      if (path == '/study-plans/sources') {
        handler.resolve(Response(requestOptions: request, data: {
          'id': 'source',
          'title': 'Study notes',
          'word_count': 300,
          'topics': [{'id': 'section-1', 'label': 'Study notes'}],
        }));
      } else if (path == '/study-plans/creation-jobs') {
        submissions.add(Map.of(request.data as Map));
        handler.resolve(Response(requestOptions: request, statusCode: 202, data: {'stage': 'pending'}));
      } else {
        expect(path, '/study-plans/creation-jobs/${submissions.last['id']}');
        poll = handler;
        pollRequest = request;
      }
    }));
    final router = GoRouter(
      initialLocation: '/wizard',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Planner overview')),
          routes: [
            GoRoute(path: 'wizard', builder: (_, _) => const StudyPlanSetupScreen(initialStep: 6)),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        studyPlanApiProvider.overrideWithValue(repository),
        studyClockProvider.overrideWithValue(() => DateTime(2031, 1, 1, 6)),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(StudyPlanSetupScreen)));
    final notifier = container.read(studyPlanSetupNotifierProvider(null).notifier);
    await tester.runAsync(() => notifier.prepareSource(documentId: 'source'));
    notifier
      ..selectContentType(LearningMode.flashcards)
      ..setDateRange(DateTime(2031, 1, 2), DateTime(2031, 1, 4))
      ..setNotificationsEnabled(false);
    await tester.pumpAndSettle();

    final create = find.widgetWithText(AppButton, 'Create Study Plan');
    final back = find.widgetWithText(AppButton, 'Back');
    await tester.tap(create);
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.widget<AppButton>(create).onPressed, isNull);
    expect(tester.widget<AppButton>(back).onPressed, isNull);
    await tester.tap(find.byTooltip('Back'));
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Step 7 of 7'), findsOneWidget);
    expect(find.text('Planner overview'), findsNothing);
    await tester.tap(create);
    await tester.pump(const Duration(seconds: 1));
    expect(submissions, hasLength(1));

    Future<void> report(Map data) async {
      expect(poll, isNotNull);
      poll!.resolve(Response(requestOptions: pollRequest!, data: data));
      poll = null;
      await tester.pump();
    }

    for (final (stage, label) in [
      ('preparing', 'Preparing your learning content…'),
      ('organizing', 'Organizing revision sessions…'),
      ('saving', 'Saving your study plan…'),
    ]) {
      await report({'stage': stage});
      expect(find.text(label), findsOneWidget);
      expect(find.text('Planner overview'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
    }
    await report({'stage': 'failed', 'error': 'Study Planner storage is temporarily unavailable.'});
    expect(find.text('Study Planner storage is temporarily unavailable.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(container.read(studyPlanSetupNotifierProvider(null)).documentId, 'source');
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(submissions, hasLength(2));
    expect(submissions.last['id'], submissions.first['id']);
    expect(submissions.last['flashcard_count'], submissions.first['flashcard_count']);
    await report({
      'stage': 'completed',
      'events': [{'status': 'scheduled', 'at': '2031-01-02T10:00:00Z'}],
    });
    await tester.pumpAndSettle();
    expect(find.text('Planner overview'), findsOneWidget);
    expect(find.text('Study plan created.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
