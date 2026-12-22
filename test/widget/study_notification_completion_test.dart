import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/widgets/learning_category_icon.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_session_screen.dart';

void main() {
  for (final mode in LearningMode.values) {
    testWidgets('${mode.name} only completes after a server-confirmed action', (
      tester,
    ) async {
      var submissions = 0;
      final item = <String, dynamic>{
        'id': 'item',
        'title': 'Topic',
        'paragraphs': ['Reading'],
        'front': 'Prompt',
        'back': 'Answer',
        'point': 'Key idea',
        'question': 'Question?',
        'options': ['Option A', 'Option B'],
        'correct': [0],
        'explanation': 'Explanation',
      };
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (request, handler) {
              if (request.method == 'PUT') submissions++;
              final completed = submissions > 0;
              handler.resolve(
                Response(
                  requestOptions: request,
                  data: {
                    'mode': mode.name,
                    'title': 'Lecture',
                    'plan_status': 'active',
                    'status': completed ? 'completed' : 'scheduled',
                    'at': DateTime.now()
                        .add(const Duration(days: 1))
                        .toIso8601String(),
                    'items': [item],
                    'progress': {
                      'completed': completed,
                      if (completed) ...{
                        'answers': {
                          'item': [0],
                        },
                        'reviewed': ['item'],
                        'score': 1,
                        'out_of': 1,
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
            builder: (_, context) => const Scaffold(body: Text('Inbox')),
          ),
          GoRoute(
            path: '/session',
            builder: (_, _) => const StudySessionScreen(
              planId: 'plan',
              sessionId: 'session',
              fromInbox: true,
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      final container = ProviderContainer(
        overrides: [
          studyPlanApiProvider.overrideWithValue(
            ApiStudyPlanRepository(DioClient(dio: dio)),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      router.push('/session');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<LearningCategoryIcon>(find.byType(LearningCategoryIcon))
            .category,
        mode.category,
      );
      expect(submissions, 0);
      Future<void> tap(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      switch (mode) {
        case LearningMode.quiz:
          await tap('Option A');
          expect(submissions, 0);
          await tap('Submit Answers');
          expect(find.text('Score: 1 / 1'), findsOneWidget);
          await tap('Back to Notifications');
        case LearningMode.flashcards:
          await tap('Reveal Answer');
          expect(submissions, 0);
          await tap('Mark Reviewed');
        case LearningMode.summary:
          await tap('Mark as Read');
        case LearningMode.keyPoints:
          await tap('Mark Reviewed');
      }
      expect(submissions, 1);
      expect(find.text('Inbox'), findsOneWidget);
      expect(container.read(confirmedStudyCompletionsProvider(null)), {
        'plan/session',
      });
    });
  }
}
