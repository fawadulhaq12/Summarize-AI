import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';

void main() {
  test(
    'custom hours, requested maximum and confirmed timestamps round-trip',
    () async {
      final dio = Dio();
      final repo = ApiStudyPlanRepository(DioClient(dio: dio));
      final slots = [DateTime.utc(2031, 4, 4, 9).millisecondsSinceEpoch];
      final requests = <RequestOptions>[];
      final saved = <String, dynamic>{};
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            if (options.method == 'POST') {
              saved.addAll(Map<String, dynamic>.from(options.data as Map));
            }
            final data = switch (options.path) {
              '/study-plans/plan' => {'config': saved},
              '/study-plans/sources/source' => {
                'id': 'source',
                'title': 'Notes',
                'word_count': 150,
                'topics': [
                  {'id': 'topic', 'label': 'Notes'},
                ],
              },
              _ => {
                'events': [
                  {
                    'id': 'test-session',
                    'plan_id': 'plan',
                    'source_id': 'source',
                    'title': 'Notes',
                    'at': '2031-04-04T10:00:00Z',
                    'status': 'scheduled',
                    'mode': 'quiz',
                    'preview': '',
                    'reminders': false,
                    'plan_status': 'active',
                    'content_state': 'preparing',
                  },
                ],
              },
            };
            handler.resolve(
              Response(requestOptions: options, statusCode: 200, data: data),
            );
          },
        ),
      );
      final plan = StudyPlanModel(
        id: 'plan',
        documentId: 'source',
        contentType: LearningMode.quiz,
        startDate: DateTime(2031, 4, 4),
        endDate: DateTime(2031, 4, 4),
        customIntervalUnit: StudyIntervalUnit.hours,
        customIntervalInput: '2',
        notificationCountInput: '5',
        selectedTopics: {'Notes'},
        topicIds: {'Notes': 'topic'},
        confirmedSlots: slots,
      );
      var gotPendingReceipt = false;
      await repo.submit(
        plan,
        'UTC',
        onPersisted: (events) {
          gotPendingReceipt =
              events.single.planId == 'plan' && !events.single.contentReady;
        },
      );
      expect(gotPendingReceipt, isTrue);
      expect(saved, containsPair('interval', 120));
      expect(saved, containsPair('interval_unit', 'hours'));
      expect(saved, containsPair('frequency', 5));
      expect(saved, containsPair('confirmed_slots', slots));
      saved
        ..remove('confirmed_slots')
        ..addAll({
          'flashcard_count': 10,
          'summary_length': 'Short',
          'key_point_count': 5,
        });
      final loaded = await repo.getPlan('plan');
      expect(loaded.intervalMinutes, 120);
      expect(loaded.customIntervalUnit, StudyIntervalUnit.hours);
      expect(loaded.customIntervalInput, '2');
      expect(loaded.maxNotifications, 5);
      expect(loaded.confirmedSlots, isEmpty);
      expect(requests.map((request) => request.method), ['POST', 'GET', 'GET']);
    },
  );

  test(
    'encodes weekdays, session quantity, timezone and selected source sections',
    () async {
      final dio = Dio();
      final repo = ApiStudyPlanRepository(DioClient(dio: dio));
      RequestOptions? request;
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            request = options;
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'stage': 'pending',
                  'events': [
                    {
                      'at': '2026-11-30T10:00:00Z',
                      'status': 'scheduled',
                      'content_state': 'preparing',
                    },
                  ],
                },
              ),
            );
          },
        ),
      );
      final plan = StudyPlanModel(
        id: 'test-plan',
        documentId: 'test-source',
        startDate: DateTime(2026, 11, 30),
        endDate: DateTime(2026, 12, 13),
        weekdays: {1, 3, 5},
        maxNotifications: 3,
        intervalMinutes: 30,
        contentType: LearningMode.quiz,
        quizQuestionCount: 3,
        quizDifficulty: 'Hard',
        flashcardCount: 40,
        selectedTopics: {'Shadow geometry'},
        topicIds: {'Shadow geometry': 'section-1'},
      );
      await repo.submit(plan, 'Asia/Karachi');
      expect(plan.totalPlanNotifications, 18);
      expect(request!.path, '/study-plans/creation-jobs');
      expect(request!.data, containsPair('weekdays', [1, 3, 5]));
      expect(request!.data, containsPair('frequency', 3));
      expect(request!.data, containsPair('content_type', 'quiz'));
      expect(request!.data, isNot(contains('modes')));
      expect(request!.data, containsPair('quiz_count', 3));
      expect(request!.data, containsPair('quiz_difficulty', 'Hard'));
      expect(request!.data, containsPair('topics', ['section-1']));
      expect(request!.data, containsPair('timezone', 'Asia/Karachi'));
      expect(request!.data, isNot(contains('flashcard_count')));
      await repo.submit(
        plan.copyWith(contentType: LearningMode.keyPoints),
        'Asia/Karachi',
        editing: true,
      );
      expect(request!.method, 'PUT');
      expect(request!.path, '/study-plans/test-plan');
      expect(request!.data, containsPair('content_type', 'keyPoints'));
      expect(request!.data, isNot(contains('modes')));
      expect(request!.data, isNot(contains('quiz_count')));
    },
  );
}
