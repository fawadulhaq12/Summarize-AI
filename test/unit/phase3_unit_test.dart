import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/flashcards/domain/models/flashcard_model.dart';
import 'package:summarizeai/features/flashcards/domain/scheduler/flashcard_scheduler.dart';
import 'package:summarizeai/features/quiz/domain/models/question_model.dart';
import 'package:summarizeai/features/quiz/domain/models/quiz_session_model.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/tasks/data/repositories/mock_tasks_repository.dart';
import 'package:summarizeai/features/tasks/domain/models/task_model.dart';

void main() {
  group('Phase 3 Unit Tests', () {
    // 1. Quiz Scoring & Session Accuracy
    test(
      '1. Quiz Session calculates accuracy, answered, skipped, and concept breakdown correctly',
      () {
        final questions = [
          const QuestionModel(
            id: 'q-1',
            documentId: 'doc-1',
            text: 'Question 1',
            options: ['A', 'B', 'C', 'D'],
            correctAnswerIndex: 0,
            explanation: 'Exp 1',
            conceptTitle: 'Supervised Learning',
          ),
          const QuestionModel(
            id: 'q-2',
            documentId: 'doc-1',
            text: 'Question 2',
            options: ['A', 'B', 'C', 'D'],
            correctAnswerIndex: 1,
            explanation: 'Exp 2',
            conceptTitle: 'Supervised Learning',
          ),
          const QuestionModel(
            id: 'q-3',
            documentId: 'doc-1',
            text: 'Question 3',
            options: ['A', 'B', 'C', 'D'],
            correctAnswerIndex: 2,
            explanation: 'Exp 3',
            conceptTitle: 'Gradient Descent',
          ),
          const QuestionModel(
            id: 'q-4',
            documentId: 'doc-1',
            text: 'Question 4',
            options: ['A', 'B', 'C', 'D'],
            correctAnswerIndex: 3,
            explanation: 'Exp 4',
            conceptTitle: 'Gradient Descent',
          ),
        ];

        // User answered Q0 correctly (0), Q1 incorrectly (2), Q2 correctly (2), Q3 skipped (null)
        final session = QuizSession(
          id: 'session-test',
          documentId: 'doc-1',
          documentTitle: 'Test Document',
          questions: questions,
          userAnswers: {0: 0, 1: 2, 2: 2},
          timeSpentSeconds: 125,
          startedAt: DateTime.now(),
        );

        expect(session.totalQuestions, 4);
        expect(session.answeredQuestionsCount, 3);
        expect(session.skippedQuestionsCount, 1);
        expect(session.correctAnswersCount, 2);
        expect(session.incorrectAnswersCount, 1);
        expect(session.accuracyPercentage, 50.0);
        expect(session.formattedTimeSpent, '02:05');

        final concepts = session.conceptPerformance;
        expect(concepts['Supervised Learning']?.total, 2);
        expect(concepts['Supervised Learning']?.correct, 1);
        expect(concepts['Supervised Learning']?.percentage, 50.0);

        expect(concepts['Gradient Descent']?.total, 2);
        expect(concepts['Gradient Descent']?.correct, 1);
        expect(concepts['Gradient Descent']?.percentage, 50.0);
      },
    );

    // 2. Flashcard Rule-based Scheduler
    test(
      '2. Flashcard Scheduler computes Leitner intervals correctly according to feedback',
      () {
        const scheduler = RuleBasedFlashcardScheduler();

        final baseCard = FlashcardModel(
          id: 'fc-test',
          documentId: 'doc-1',
          front: 'Front prompt',
          back: 'Back definition',
          conceptTitle: 'Concepts',
          intervalDays: 2,
          repetitionCount: 1,
          easeFactor: 2.5,
        );

        // Feedback: Again -> resets interval to 1 day and repetition to 0
        final againCard = scheduler.scheduleNextReview(
          baseCard,
          FlashcardReviewFeedback.again,
        );
        expect(againCard.intervalDays, 1);
        expect(againCard.repetitionCount, 0);

        // Feedback: Hard -> scales interval by 1.2
        final hardCard = scheduler.scheduleNextReview(
          baseCard,
          FlashcardReviewFeedback.hard,
        );
        expect(hardCard.intervalDays, (2 * 1.2).round());
        expect(hardCard.repetitionCount, 2);

        // Feedback: Good -> increases interval using ease factor
        final goodCard = scheduler.scheduleNextReview(
          baseCard,
          FlashcardReviewFeedback.good,
        );
        expect(goodCard.intervalDays, 3); // 2nd repetition default
        expect(goodCard.repetitionCount, 2);

        // Feedback: Easy -> scales with 1.3 bonus
        final easyCard = scheduler.scheduleNextReview(
          baseCard,
          FlashcardReviewFeedback.easy,
        );
        expect(easyCard.intervalDays >= 4, true);
        expect(easyCard.easeFactor > 2.5, true);
      },
    );

    // 3. Study Plan Reminder Interval Validation
    test(
      '3. Study Plan validation properly detects when reminder interval exceeds active study window',
      () {
        // 9:00 AM to 5:00 PM (8 hours = 480 minutes)
        // 4 reminders with 180 min interval needs 3 * 180 = 540 minutes -> INVALID!
        final invalidPlan = StudyPlanModel(
          id: 'plan-invalid',
          documentId: 'doc-1',
          documentTitle: 'Test Document',
          dailyReminderCount: 4,
          minIntervalMinutes: 180,
          activeStartHour: 9,
          activeStartMinute: 0,
          activeEndHour: 17,
          activeEndMinute: 0,
          startDate: DateTime.now(),
        );

        expect(invalidPlan.activeWindowMinutes, 480);
        expect(invalidPlan.requiredWindowMinutes, 540);
        expect(invalidPlan.isScheduleValid, false);
        expect(
          invalidPlan.validationErrorMessage,
          contains('requires at least 9.0 hours'),
        );

        // Valid plan: 8:00 AM to 8:00 PM (12 hours = 720 minutes) -> VALID!
        final validPlan = invalidPlan.copyWith(
          activeStartHour: 8,
          activeEndHour: 20,
        );

        expect(validPlan.activeWindowMinutes, 720);
        expect(validPlan.isScheduleValid, true);
        expect(validPlan.validationErrorMessage, isNull);
      },
    );

    // 4. Tasks Repository Operations & Overdue Logic
    test('4. Tasks CRUD and overdue detection functions accurately', () async {
      final repo = MockTasksRepository();
      final initialTasks = await repo.getTasks();
      expect(initialTasks.isNotEmpty, true);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // Create new task
      final newTask = TaskModel(
        id: 'task-custom',
        title: 'Custom Algorithm Study',
        category: 'Algorithms',
        priority: TaskPriority.high,
        dueDate: today.add(const Duration(days: 1)),
        isCompleted: false,
      );

      await repo.addTask(newTask);
      final tasksAfterAdd = await repo.getTasks();
      expect(tasksAfterAdd.any((t) => t.id == 'task-custom'), true);

      // Toggle completion
      await repo.toggleTaskCompleted('task-custom');
      final updatedTasks = await repo.getTasks();
      final target = updatedTasks.firstWhere((t) => t.id == 'task-custom');
      expect(target.isCompleted, true);

      // Overdue logic: due yesterday and not completed is overdue
      final overdueTask = TaskModel(
        id: 'overdue-1',
        title: 'Past Assignment',
        dueDate: today.subtract(const Duration(days: 2)),
        isCompleted: false,
      );
      expect(overdueTask.isOverdue, true);

      // If completed, it is not considered overdue
      expect(overdueTask.copyWith(isCompleted: true).isOverdue, false);

      // Delete task
      await repo.deleteTask('task-custom');
      final finalTasks = await repo.getTasks();
      expect(finalTasks.any((t) => t.id == 'task-custom'), false);
    });
  });
}
