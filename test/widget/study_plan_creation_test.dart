import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_reminders.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

void main() {
  testWidgets(
    'Step 7 checks persistence before resubmitting an uncertain plan',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        StudyReminders.channel,
        (_) async => 'UTC',
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(StudyReminders.channel, null),
      );
      SharedPreferences.setMockInitialValues({});
      final storage = (await tester.runAsync(StorageService.init))!;
      final submissions = <Map>[];
      final checks = <String>[];
      final dio = Dio();
      final repository = ApiStudyPlanRepository(DioClient(dio: dio));
      RequestInterceptorHandler? pending;
      RequestOptions? pendingRequest;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            final path = request.path;
            if (path == '/study-plans/sources') {
              handler.resolve(
                Response(
                  requestOptions: request,
                  data: {
                    'id': 'source',
                    'title': 'Study notes',
                    'word_count': 300,
                    'topics': [
                      {'id': 'section-1', 'label': 'Study notes'},
                    ],
                  },
                ),
              );
            } else if (path == '/study-plans/creation-jobs') {
              submissions.add(Map.of(request.data as Map));
              pending = handler;
              pendingRequest = request;
            } else if (path.startsWith('/study-plans/creation-jobs/')) {
              expect(request.method, 'GET');
              checks.add(path);
              pending = handler;
              pendingRequest = request;
            } else {
              expect(path, '/study-plans/events');
              handler.resolve(Response(requestOptions: request, data: []));
            }
          },
        ),
      );
      final router = GoRouter(
        initialLocation: '/wizard',
        routes: [
          GoRoute(
            path: '/',
            name: RouteNames.study,
            builder: (_, _) => const Scaffold(body: Text('Planner overview')),
            routes: [
              GoRoute(
                path: 'wizard',
                builder: (_, _) => const StudyPlanSetupScreen(initialStep: 6),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            secureStorageServiceProvider.overrideWithValue(
              SecureStorageService(useFallback: true),
            ),
            studyPlanApiProvider.overrideWithValue(repository),
            studyClockProvider.overrideWithValue(() => DateTime(2031, 1, 1, 6)),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(StudyPlanSetupScreen)),
      );
      final notifier = container.read(
        studyPlanSetupNotifierProvider(null).notifier,
      );
      await tester.runAsync(() => notifier.prepareSource(documentId: 'source'));
      notifier
        ..selectContentType(LearningMode.flashcards)
        ..setDateRange(DateTime(2031, 1, 2), DateTime(2031, 1, 4))
        ..setNotificationsEnabled(false);
      await tester.pumpAndSettle();

      final create = find.widgetWithText(FilledButton, 'Create Study Plan');
      final createPosition = tester.getCenter(create);
      await tester.tap(create);
      await tester.pump();
      expect(find.text('Creating plan…'), findsOneWidget);
      expect(tester.widget<FilledButton>(create).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Step 7 of 7'), findsOneWidget);
      expect(find.text('Planner overview'), findsNothing);
      await tester.tapAt(createPosition);
      await tester.pump(const Duration(seconds: 1));
      expect(submissions, hasLength(1));

      expect(pending, isNotNull);
      pending!.resolve(
        Response(
          requestOptions: pendingRequest!,
          statusCode: 202,
          data: {'stage': 'pending'},
        ),
      );
      pending = null;
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Couldn’t confirm whether your plan was saved'),
        findsOneWidget,
      );
      expect(find.text('Creating plan…'), findsNothing);
      expect(
        container.read(studyPlanSetupNotifierProvider(null)).documentId,
        'source',
      );
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(submissions, hasLength(1));
      expect(checks, [
        '/study-plans/creation-jobs/${submissions.single['id']}',
      ]);
      expect(pending, isNotNull);
      pending!.resolve(
        Response(
          requestOptions: pendingRequest!,
          statusCode: 200,
          data: {
            'stage': 'preparing',
            'events': [
              {
                'id': 'session',
                'plan_id': submissions.last['id'],
                'source_id': 'source',
                'title': 'Study notes',
                'at': '2031-01-02T10:00:00Z',
                'mode': 'flashcards',
                'status': 'scheduled',
                'preview': '',
                'reminders': false,
                'plan_status': 'active',
                'content_state': 'preparing',
              },
            ],
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Planner overview'), findsOneWidget);
      expect(find.text('Study plan saved.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
