import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_session_screen.dart';

Widget _app(Response<dynamic> Function(RequestOptions) respond) {
  final dio = Dio();
  dio.interceptors.add(
    InterceptorsWrapper(onRequest: (request, handler) => handler.resolve(respond(request))),
  );
  return ProviderScope(
    overrides: [
      studyPlanApiProvider.overrideWithValue(ApiStudyPlanRepository(DioClient(dio: dio))),
    ],
    child: const MaterialApp(home: StudySessionScreen(planId: 'plan', sessionId: 'session')),
  );
}

void main() {
  testWidgets('resumes a quiz with an answer saved from a notification', (tester) async {
    Map<String, dynamic>? submission;
    await tester.pumpWidget(_app((request) {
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
                if (submitted) ...{
                  'correct': [0],
                  'explanation': 'The source identifies the central shadow.',
                },
              },
          ],
          'progress': submitted
              ? {'completed': true, 'score': 2, 'out_of': 2}
              : {'completed': false, 'answers': {'first': [0]}},
        },
      );
    }));
    await tester.pumpAndSettle();
    final second = find.text('Umbra second');
    await tester.ensureVisible(second);
    await tester.tap(second);
    await tester.pumpAndSettle();
    final submit = find.text('Submit Answers');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(submission, {'answers': {'first': [0], 'second': [0]}});
  });

  testWidgets('quiz feedback appears only after answers are submitted and stored', (tester) async {
    Map<String, dynamic>? submission;
    await tester.pumpWidget(_app((request) {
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
              ? {'completed': true, 'score': 1, 'out_of': 1, 'answers': {'question': [0]}}
              : {},
        },
      );
    }));
    await tester.pumpAndSettle();
    expect(find.text('The central shadow is called the umbra.'), findsNothing);
    await tester.tap(find.text('Umbra'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Submit Answers'));
    await tester.tap(find.text('Submit Answers'));
    await tester.pumpAndSettle();
    expect(submission, {'answers': {'question': [0]}});
    expect(find.text('Score: 1 / 1'), findsOneWidget);
    expect(find.text('The central shadow is called the umbra.'), findsOneWidget);
  });

  testWidgets('flashcard answers stay hidden until reveal and review is stored', (tester) async {
    Map<String, dynamic>? submission;
    await tester.pumpWidget(_app((request) {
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
          'progress': reviewed ? {'completed': true, 'reviewed': ['card']} : {},
        },
      );
    }));
    await tester.pumpAndSettle();
    expect(find.text('Umbra'), findsNothing);
    await tester.tap(find.text('Reveal Answer'));
    await tester.pumpAndSettle();
    expect(find.text('Umbra'), findsOneWidget);
    await tester.tap(find.text('Mark Reviewed'));
    await tester.pumpAndSettle();
    expect(submission, {'reviewed': ['card']});
    expect(find.text('Card 1 of 1 · 1 reviewed'), findsOneWidget);
  });
}
