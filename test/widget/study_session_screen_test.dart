import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/theme/app_colors.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/review_event_model.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_quiz_sessions_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_session_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/revision_calendar_screen.dart';

Widget _app(
  Response<dynamic> Function(RequestOptions) respond, {
  bool fromNotification = false,
  bool dark = false,
  String? questionId,
}) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (request, handler) => handler.resolve(respond(request)),
    ),
  );
  return ProviderScope(
    overrides: [
      studyPlanApiProvider.overrideWithValue(
        ApiStudyPlanRepository(DioClient(dio: dio)),
      ),
    ],
    child: MaterialApp(
      theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
      home: StudySessionScreen(
        planId: 'plan',
        sessionId: 'session',
        fromNotification: fromNotification,
        questionId: questionId,
      ),
    ),
  );
}

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'compact study sessions match the reference layout (${dark ? 'dark' : 'light'})',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(297, 594);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final questions = [
          'When does privacy invasion occur?',
          'What can expose personal data?',
          'What is a privacy risk of online tracking?',
        ];
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              studyClockProvider.overrideWithValue(
                () => DateTime(2026, 12, 22, 15),
              ),
              calendarEventsProvider.overrideWith(
                (_) async => [
                  for (var i = 0; i < questions.length; i++)
                    ReviewEventModel(
                      id: 'session-$i',
                      planId: 'plan',
                      documentId: 'source',
                      documentTitle: 'Privacy and Anonymity',
                      mode: LearningMode.quiz,
                      scheduledDateTime: DateTime(
                        2026,
                        12,
                        22,
                        14,
                        28 + i * 11,
                      ),
                      status: i < 2
                          ? ReviewSessionStatus.completed
                          : ReviewSessionStatus.delivered,
                      quizQuestionCount: 1,
                      quizAnsweredCount: i < 2 ? 1 : 0,
                      quizScore: i == 0 ? 1 : 0,
                      quizPreview: {
                        'question': questions[i],
                        'options': ['One', 'Two', 'Three', 'Four'],
                        if (i < 2) ...{
                          'answer': [i],
                          'correct': [0],
                        },
                      },
                    ),
                ],
              ),
            ],
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: const StudyQuizSessionsScreen(planId: 'plan'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('2 of 3 answered'), findsOneWidget);
        expect(find.text('Tue, 22 Dec 2026'), findsOneWidget);
        expect(find.byTooltip('Expand session'), findsNWidgets(3));
        expect(find.text('Your answer'), findsNothing);
        expect(find.text('Attempt quiz'), findsOneWidget);
        for (final label in [
          'Study sessions',
          '2 of 3 answered',
          ...questions,
        ]) {
          final richText = tester.widget<RichText>(
            find.descendant(
              of: find.text(label),
              matching: find.byType(RichText),
            ),
          );
          expect(
            richText.text.style?.color,
            dark ? AppColors.darkTextPrimary : Colors.black,
          );
        }
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          closeTo(2 / 3, .001),
        );
        for (final (time, status, question) in [
          ('2:28 PM', 'Correct', questions[0]),
          ('2:39 PM', 'Incorrect', questions[1]),
          ('2:50 PM', 'Unanswered', questions[2]),
        ]) {
          final badge = tester.getRect(find.text(status));
          expect(badge.left, greaterThanOrEqualTo(12));
          expect(badge.right, lessThanOrEqualTo(285));
          expect(
            badge.center.dy,
            greaterThanOrEqualTo(tester.getCenter(find.text(time)).dy - 2),
          );
          expect(
            badge.bottom,
            lessThan(tester.getTopLeft(find.text(question)).dy),
          );
        }
        await tester.tap(find.byTooltip('Expand session').first);
        await tester.pumpAndSettle();
        expect(find.text('Your answer'), findsOneWidget);
        expect(find.text('View quiz'), findsOneWidget);
        await tester.tap(find.byTooltip('Collapse session'));
        await tester.pumpAndSettle();
        expect(find.text('Your answer'), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  test(
    'quiz question progress includes partially answered sessions and excludes cancellation',
    () {
      ReviewEventModel event(
        String id,
        int answered,
        int total,
        ReviewSessionStatus status,
      ) => ReviewEventModel(
        id: id,
        planId: 'plan',
        documentId: 'source',
        documentTitle: 'Notes',
        mode: LearningMode.quiz,
        scheduledDateTime: DateTime(2030),
        status: status,
        quizAnsweredCount: answered,
        quizQuestionCount: total,
      );
      final sessions = [
        event('a', 1, 2, ReviewSessionStatus.delivered),
        event('b', 1, 3, ReviewSessionStatus.pending),
        event('c', 0, 1, ReviewSessionStatus.cancelled),
      ];
      final progress = StudyPlanSessionProgress.fromEvents(
        sessions,
        countQuizQuestions: true,
      );
      expect(progress.completed, 2);
      expect(progress.total, 5);
      expect(progress.fraction, .4);
      expect(StudyPlanSessionProgress.fromEvents(sessions).completed, 0);
    },
  );

  for (final mode in [
    LearningMode.summary,
    LearningMode.flashcards,
    LearningMode.keyPoints,
  ]) {
    testWidgets(
      '${mode.label} opens shared cards, expands and persists completion',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(340, 780);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final now = DateTime.now();
        final at = DateTime(now.year, now.month, now.day, 0, 1);
        final flashcards = mode == LearningMode.flashcards;
        final summary = mode == LearningMode.summary;
        final completedLabel = summary ? 'read' : 'reviewed';
        final action = summary
            ? 'Read summary'
            : flashcards
            ? 'Review flashcards'
            : 'Review key points';
        final items = [
          if (summary)
            {
              'id': 'first',
              'title': 'Current',
              'paragraphs': ['Current is charge flow.'],
            }
          else if (flashcards) ...[
            {'id': 'first', 'front': 'What flows?', 'back': 'Charge'},
            {
              'id': 'second',
              'front': 'What measures voltage?',
              'back': 'Voltmeter',
            },
          ] else
            {'id': 'first', 'point': 'Current is measured in amperes.'},
        ];
        final preview = summary
            ? 'Current is charge flow.'
            : flashcards
            ? 'What flows?'
            : 'Current is measured in amperes.';
        final reviewed = <String>{};
        var saves = 0;
        final dio = Dio();
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              if (request.method == 'PUT') {
                saves++;
                reviewed.addAll(
                  List<String>.from(request.data['reviewed'] as List),
                );
              }
              handler.resolve(
                Response(
                  requestOptions: request,
                  statusCode: 200,
                  data: {
                    'mode': mode.name,
                    'title': 'Circuit notes',
                    'at': at.toIso8601String(),
                    'status': reviewed.length == items.length
                        ? 'completed'
                        : 'delivered',
                    'items': items,
                    'progress': {
                      'completed': reviewed.length == items.length,
                      'reviewed': reviewed.toList(),
                    },
                  },
                ),
              );
            },
          ),
        );
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              name: 'study',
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
            GoRoute(
              path: '/detail/:planId/:sessionId',
              name: 'studySession',
              builder: (_, state) => StudySessionScreen(
                planId: state.pathParameters['planId']!,
                sessionId: state.pathParameters['sessionId']!,
                fromQuizSessions: true,
              ),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              studyPlanApiProvider.overrideWithValue(
                ApiStudyPlanRepository(DioClient(dio: dio)),
              ),
              calendarEventsProvider.overrideWith(
                (_) async => [
                  ReviewEventModel(
                    id: 'session',
                    planId: 'plan',
                    sessionId: 'session',
                    documentId: 'source',
                    documentTitle: 'Circuit notes',
                    mode: mode,
                    scheduledDateTime: at,
                    status: reviewed.length == items.length
                        ? ReviewSessionStatus.completed
                        : ReviewSessionStatus.delivered,
                    preview: 'Old preview',
                    learningPreview: preview,
                    assignedCount: items.length,
                    reviewedCount: reviewed.length,
                  ),
                ],
              ),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              theme: summary ? AppTheme.lightTheme : AppTheme.darkTheme,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('1 session'));
        await tester.pumpAndSettle();
        expect(find.text('Study sessions'), findsOneWidget);
        expect(find.text('0 of 1 $completedLabel'), findsOneWidget);
        expect(find.text('Delivered'), findsNothing);
        expect(find.text(preview), findsOneWidget);
        await tester.tap(find.byTooltip('Expand session'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Collapse session'), findsOneWidget);
        expect(find.textContaining(preview), findsOneWidget);
        if (flashcards) expect(find.text('Charge'), findsNothing);
        await tester.tap(find.byTooltip('Collapse session'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
        expect(saves, 0);
        if (flashcards) {
          expect(find.text('Charge'), findsNothing);
          await tester.tap(find.text('Reveal Answer'));
          await tester.pumpAndSettle();
          expect(find.text('Charge'), findsOneWidget);
          await tester.tap(find.text('Mark Reviewed'));
          await tester.pumpAndSettle();
          expect(find.text('Card 1 of 2 · 1 reviewed'), findsOneWidget);
          expect(find.text('Done'), findsNothing);
          await tester.tap(find.text('Next'));
          await tester.pumpAndSettle();
          expect(find.text('Voltmeter'), findsNothing);
          await tester.tap(find.text('Reveal Answer'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mark Reviewed'));
        } else {
          await tester.tap(
            find.text(summary ? 'Mark as Read' : 'Mark Reviewed'),
          );
        }
        await tester.pumpAndSettle();
        expect(reviewed.length, items.length);
        expect(saves, flashcards ? 2 : 1);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(find.text('1 of 1 $completedLabel'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator).first,
              )
              .value,
          1,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'a notification-linked question opens its saved result in dark mode',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 650);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        _app(
          (request) {
            expect(request.method, isNot('PUT'));
            return Response(
              requestOptions: request,
              statusCode: 200,
              data: {
                'mode': 'quiz',
                'title': 'Circuits',
                'at': DateTime.now()
                    .subtract(const Duration(hours: 1))
                    .toIso8601String(),
                'items': [
                  {
                    'id': 'first',
                    'question': 'First question',
                    'options': ['One', 'Two', 'Three', 'Four'],
                  },
                  {
                    'id': 'second',
                    'question': 'Second question',
                    'options': ['Volts', 'Joules', 'Ohms', 'Watts'],
                    'correct': [2],
                    'explanation': 'Electrical resistance is measured in ohms.',
                  },
                ],
                'progress': {
                  'completed': false,
                  'answers': {
                    'second': [2],
                  },
                },
              },
            );
          },
          fromNotification: true,
          questionId: 'second',
          dark: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Question 2 of 2'), findsOneWidget);
      expect(find.text('First question'), findsNothing);
      expect(find.text('C. Ohms'), findsOneWidget);
      expect(
        find.text('Electrical resistance is measured in ohms.'),
        findsOneWidget,
      );
      expect(find.text('Answer saved'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'sessions expand and a missed quiz saves once, shows its result and returns to updated progress',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final at = DateTime.now().subtract(const Duration(hours: 3));
      const question = 'Which describes current?';
      const options = ['Charge flow', 'Voltage', 'Resistance'];
      var attempts = 0;
      int? saved;
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            if (request.method == 'PUT') {
              attempts++;
              if (attempts == 1) {
                handler.reject(DioException(requestOptions: request));
                return;
              }
              saved = (request.data['answers']['item'] as List).single as int;
            }
            handler.resolve(
              Response(
                requestOptions: request,
                statusCode: 200,
                data: {
                  'mode': 'quiz',
                  'title': 'Circuits',
                  'at': at.toIso8601String(),
                  'status': saved == null ? 'missed' : 'completed',
                  'items': [
                    {
                      'id': 'item',
                      'question': question,
                      'options': options,
                      if (saved != null) 'correct': [0],
                    },
                  ],
                  'progress': {
                    'completed': saved != null,
                    if (saved != null)
                      'answers': {
                        'item': [saved],
                      },
                  },
                },
              ),
            );
          },
        ),
      );
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            name: 'studyQuizSessions',
            builder: (_, _) => const StudyQuizSessionsScreen(planId: 'plan'),
          ),
          GoRoute(
            path: '/quiz/:planId/:sessionId',
            name: 'studySession',
            builder: (_, state) => StudySessionScreen(
              planId: state.pathParameters['planId']!,
              sessionId: state.pathParameters['sessionId']!,
              fromQuizSessions: true,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyPlanApiProvider.overrideWithValue(
              ApiStudyPlanRepository(DioClient(dio: dio)),
            ),
            calendarEventsProvider.overrideWith(
              (_) async => [
                ReviewEventModel(
                  id: 'session',
                  planId: 'plan',
                  documentId: 'source',
                  documentTitle: 'Circuits',
                  mode: LearningMode.quiz,
                  scheduledDateTime: at,
                  status: saved == null
                      ? ReviewSessionStatus.missed
                      : ReviewSessionStatus.completed,
                  quizPreview: {
                    'question': question,
                    'options': options,
                    if (saved != null) ...{
                      'answer': [saved],
                      'correct': [0],
                    },
                  },
                ),
              ],
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Study sessions'), findsOneWidget);
      expect(find.text('0 of 1 answered'), findsOneWidget);
      await tester.tap(find.byTooltip('Expand session'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Collapse session'), findsOneWidget);
      await tester.tap(find.text('Attempt quiz'));
      await tester.pumpAndSettle();
      expect(find.text('C. Resistance'), findsOneWidget);
      expect(find.textContaining('D. '), findsNothing);
      expect(find.text('Answer saved'), findsNothing);
      await tester.tap(find.text('B. Voltage'));
      await tester.pumpAndSettle();
      expect(attempts, 1);
      expect(find.text('Correct answer: A. Charge flow'), findsNothing);
      expect(find.text('Answer saved'), findsNothing);
      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(saved, 1);
      expect(find.text('Incorrect'), findsOneWidget);
      expect(find.text('Correct answer: A. Charge flow'), findsOneWidget);
      expect(find.text('Answer saved'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 1 answered'), findsOneWidget);
      expect(find.text('Incorrect'), findsOneWidget);
      expect(find.text('Your answer'), findsOneWidget);
      await tester.tap(find.text('View quiz'));
      await tester.pumpAndSettle();
      expect(find.text('Answer saved'), findsOneWidget);
      expect(attempts, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'notification quiz opens one question with four individually saved options',
    (tester) async {
      final answers = <String, List<int>>{};
      await tester.pumpWidget(
        _app((request) {
          if (request.method == 'PUT' &&
              request.queryParameters['single_answer'] == true) {
            final submitted = (request.data as Map)['answers'] as Map;
            for (final entry in submitted.entries) {
              answers[entry.key as String] = List<int>.from(
                entry.value as List,
              );
            }
          }
          return Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'mode': 'quiz',
              'title': 'Circuits',
              'quiz_type': 'Single-Answer Multiple Choice',
              'items': [
                for (final id in ['first', 'second'])
                  {
                    'id': id,
                    'question': 'Question $id',
                    'options': ['One $id', 'Two $id', 'Three $id', 'Four $id'],
                    if (answers.containsKey(id)) ...{
                      'correct': [0],
                      'explanation': 'Source explanation',
                    },
                  },
              ],
              'progress': {
                'completed': answers.length == 2,
                'answers': Map.of(answers),
                'score': answers.values
                    .where((value) => value.single == 0)
                    .length,
                'out_of': 2,
              },
            },
          );
        }, fromNotification: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('D. Four first'), findsOneWidget);
      expect(find.text('A. One second'), findsNothing);
      await tester.ensureVisible(find.text('C. Three first'));
      await tester.tap(find.text('C. Three first'));
      await tester.pumpAndSettle();
      expect(answers, {
        'first': [2],
      });
      expect(find.text('Not quite right'), findsOneWidget);
      expect(find.text('Source explanation'), findsOneWidget);
      expect(find.text('Answer saved'), findsOneWidget);
      expect(find.text('D. Four second'), findsNothing);
      await tester.tap(find.text('Next question'));
      await tester.pumpAndSettle();
      expect(find.text('D. Four second'), findsOneWidget);
      await tester.tap(find.text('A. One second'));
      await tester.pumpAndSettle();
      expect(answers, {
        'first': [2],
        'second': [0],
      });
      expect(find.text('Correct answer'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    },
  );

  testWidgets('resumes a quiz with an answer saved from a notification', (
    tester,
  ) async {
    Map<String, dynamic>? submission;
    await tester.pumpWidget(
      _app((request) {
        final submitted = request.method == 'PUT';
        if (submitted) submission = request.data as Map<String, dynamic>;
        return Response(
          requestOptions: request,
          statusCode: 200,
          data: {
            'mode': 'quiz',
            'title': 'Solar Eclipses',
            'items': [
              for (final id in ['first', 'second'])
                {
                  'id': id,
                  'question': 'Question $id',
                  'options': ['Umbra $id', 'Penumbra $id'],
                  if (submitted || id == 'first') ...{
                    'correct': [0],
                    'explanation': 'The source identifies the central shadow.',
                  },
                },
            ],
            'progress': submitted
                ? {
                    'completed': true,
                    'score': 2,
                    'out_of': 2,
                    'answers': {
                      'first': [0],
                      'second': [0],
                    },
                  }
                : {
                    'completed': false,
                    'answers': {
                      'first': [0],
                    },
                  },
          },
        );
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 2'), findsOneWidget);
    final second = find.text('A. Umbra second');
    await tester.ensureVisible(second);
    await tester.tap(second);
    await tester.pumpAndSettle();
    expect(submission, {
      'answers': {
        'second': [0],
      },
    });
  });

  testWidgets(
    'quiz feedback appears only after answers are submitted and stored',
    (tester) async {
      Map<String, dynamic>? submission;
      await tester.pumpWidget(
        _app((request) {
          final submitted = request.method == 'PUT';
          if (submitted) submission = request.data as Map<String, dynamic>;
          return Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'mode': 'quiz',
              'title': 'Solar Eclipses',
              'items': [
                {
                  'id': 'question',
                  'question': 'What is the central shadow called?',
                  'options': ['Umbra', 'Penumbra', 'Corona', 'Axis'],
                  if (submitted) ...{
                    'correct': [0],
                    'explanation': 'The central shadow is called the umbra.',
                  },
                },
              ],
              'progress': submitted
                  ? {
                      'completed': true,
                      'score': 1,
                      'out_of': 1,
                      'answers': {
                        'question': [0],
                      },
                    }
                  : {},
            },
          );
        }),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('The central shadow is called the umbra.'),
        findsNothing,
      );
      expect(find.text('Answer saved'), findsNothing);
      await tester.tap(find.text('A. Umbra'));
      await tester.pumpAndSettle();
      expect(submission, {
        'answers': {
          'question': [0],
        },
      });
      expect(find.text('Correct answer'), findsOneWidget);
      expect(find.text('Answer saved'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
    },
  );

  testWidgets(
    'flashcard answers stay hidden until reveal and review is stored',
    (tester) async {
      Map<String, dynamic>? submission;
      await tester.pumpWidget(
        _app((request) {
          final reviewed = request.method == 'PUT';
          if (reviewed) submission = request.data as Map<String, dynamic>;
          return Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'mode': 'flashcards',
              'title': 'Solar Eclipses',
              'items': [
                {'id': 'card', 'front': 'Central shadow', 'back': 'Umbra'},
              ],
              'progress': reviewed
                  ? {
                      'completed': true,
                      'reviewed': ['card'],
                    }
                  : {},
            },
          );
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Umbra'), findsNothing);
      await tester.tap(find.text('Reveal Answer'));
      await tester.pumpAndSettle();
      expect(find.text('Umbra'), findsOneWidget);
      await tester.tap(find.text('Mark Reviewed'));
      await tester.pumpAndSettle();
      expect(submission, {
        'reviewed': ['card'],
      });
      expect(find.text('Card 1 of 1 · 1 reviewed'), findsOneWidget);
    },
  );
}
