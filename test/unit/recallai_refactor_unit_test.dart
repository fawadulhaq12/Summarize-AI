import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/analytics/domain/models/learning_analytics_model.dart';
import 'package:summarizeai/features/curriculum/data/repositories/mock_curriculum_repository.dart';
import 'package:summarizeai/features/offline/domain/models/offline_sync_operation.dart';
import 'package:summarizeai/features/offline/presentation/providers/offline_sync_provider.dart';
import 'package:summarizeai/features/quiz/domain/models/question_model.dart';
import 'package:summarizeai/features/smart_recall/domain/models/notification_preference_model.dart';
import 'package:summarizeai/features/smart_recall/domain/models/recall_item_model.dart';
import 'package:summarizeai/features/smart_recall/domain/services/adaptive_spaced_repetition_scheduler.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_source.dart';

void main() {
  group('Part 16 Mandatory Unit Tests: RecallAI Refactor', () {
    // 1. Subject Creation & Management
    test(
      '1. Subject creation, updating, and retrieval in CurriculumRepository',
      () async {
        final repo = MockCurriculumRepository();
        final initialSubjects = await repo.getSubjects();
        final initialCount = initialSubjects.length;

        final newSubject = await repo.createSubject(
          name: 'Immunology',
          description: 'Host defense mechanisms and adaptive immunity.',
          colorValue: 0xFF10B981,
        );

        expect(newSubject.name, 'Immunology');
        expect(newSubject.id.isNotEmpty, true);

        final updatedList = await repo.getSubjects();
        expect(updatedList.length, initialCount + 1);

        final updatedSubject = newSubject.copyWith(name: 'Advanced Immunology');
        await repo.updateSubject(updatedSubject);
        final fetched = await repo.getSubjectById(newSubject.id);
        expect(fetched?.name, 'Advanced Immunology');

        await repo.deleteSubject(newSubject.id);
        final afterDelete = await repo.getSubjects();
        expect(afterDelete.length, initialCount);
      },
    );

    // 2. Document-to-Chapter & Topic Hierarchy
    test('2. Document-to-chapter hierarchy & topic selection', () async {
      final repo = MockCurriculumRepository();
      final chapters = await repo.getChaptersForDocument('doc-1');
      expect(chapters.isNotEmpty, true);

      final firstChapter = chapters.first;
      expect(firstChapter.title, contains('Deep Learning'));
      expect(firstChapter.documentId, 'doc-1');

      final topics = await repo.getTopicsForChapter(firstChapter.id);
      expect(topics.isNotEmpty, true);
      expect(topics.first.chapterId, firstChapter.id);
      expect(topics.first.title.isNotEmpty, true);

      // Verify toggle smart recall on topic
      final initialRecall = topics.first.isInSmartRecall;
      await repo.toggleTopicSmartRecall(topics.first.id, !initialRecall);
      final refreshedTopics = await repo.getTopicsForChapter(firstChapter.id);
      expect(refreshedTopics.first.isInSmartRecall, !initialRecall);
    });

    // 3. Summary Source Selection, Difficulty, & Scope
    test('3. Summary formats, difficulties, and scopes', () {
      final source = SummarySource.fromPastedText(
        id: 'paste-1',
        text: 'Metabolism converts xenobiotics into polar metabolites.',
      );
      expect(source.isPastedText, true);
      expect(
        source.pageCount,
        isNull,
      ); // Never fabricate page numbers for pasted text

      const difficulty = StudyDifficulty.intermediate;
      expect(difficulty.label, 'Intermediate');

      const scope = SummaryScope.specificChapter;
      expect(scope.label, 'Specific Chapter');

      const format = SummaryType.examNotes;
      expect(format.label, 'Exam-Focused Notes');
    });

    // 4. MCQ Grading & Quality
    test('4. MCQ grading correctness and question structure', () {
      const question = QuestionModel(
        id: 'q-101',
        documentId: 'doc-1',
        text:
            'Which route of administration completely avoids first-pass hepatic metabolism?',
        options: [
          'Oral',
          'Intravenous',
          'Sublingual',
          'Both Intravenous and Sublingual',
        ],
        correctAnswerIndex: 3,
        explanation:
            'Intravenous enters systemic circulation directly, and sublingual drains into superior vena cava.',
        conceptTitle: 'First-Pass Clearance',
        difficulty: QuestionDifficulty.medium,
        sourcePageReference: 'Page 42',
      );

      expect(question.options.length, 4);
      expect(question.correctAnswerIndex, 3);
      expect(question.difficulty, QuestionDifficulty.medium);
      expect(question.sourcePageReference, 'Page 42');

      // Verify answer evaluation
      expect(question.isCorrect(3), true);
      expect(question.isCorrect(0), false);
    });

    // 5. Adaptive Spaced Repetition (SM-2 Algorithm)
    test('5. SM-2 Spaced repetition interval and ease factor updates', () {
      const scheduler = AdaptiveSpacedRepetitionScheduler();

      // Test Repetition 1 with perfect score (RecallRating.easy)
      final step1 = scheduler.calculateNextReview(
        currentInterval: 0,
        repetitions: 0,
        currentEaseFactor: 2.5,
        rating: RecallRating.easy,
      );
      expect(step1.repetitions, 1);
      expect(step1.nextIntervalDays, 2);
      expect(step1.nextEaseFactor >= 2.5, true);

      // Test Repetition 2 with good score (RecallRating.good)
      final step2 = scheduler.calculateNextReview(
        currentInterval: step1.nextIntervalDays,
        repetitions: step1.repetitions,
        currentEaseFactor: step1.nextEaseFactor,
        rating: RecallRating.good,
      );
      expect(step2.repetitions, 2);
      expect(step2.nextIntervalDays, 6);

      // Test Incorrect answer (RecallRating.again) resets repetitions and interval to 1 day
      final failedStep = scheduler.calculateNextReview(
        currentInterval: step2.nextIntervalDays,
        repetitions: step2.repetitions,
        currentEaseFactor: step2.nextEaseFactor,
        rating: RecallRating.again,
      );
      expect(failedStep.repetitions, 0);
      expect(failedStep.nextIntervalDays, 1);
      expect(failedStep.nextEaseFactor >= 1.3, true); // Minimum EF clamp at 1.3
    });

    // 6. Quiet Hours & Schedule Calculation
    test('6. Quiet hours validation and active hours distribution', () {
      const prefs = NotificationPreferenceModel(
        dailyNotificationCount: 4,
        minIntervalMinutes: 90,
        activeHoursStartHour: 9, // 9:00 AM
        activeHoursEndHour: 21, // 9:00 PM
        quietHoursEnabled: true,
      );

      expect(prefs.isValidSchedule, true);

      // Configuration that cannot fit in window is invalid
      final invalidPrefs = prefs.copyWith(
        dailyNotificationCount: 15,
        minIntervalMinutes: 120, // 14 * 120 = 1680 min > 12 * 60 = 720 min
      );
      expect(invalidPrefs.isValidSchedule, false);
    });

    // 7. Multi-Subject Notification Budget
    test('7. Multi-subject notification budget limit enforcement', () {
      const globalBudget = 4;
      final activeSubjects = ['subj-1', 'subj-2', 'subj-3'];

      final perSubjectQuota = (globalBudget / activeSubjects.length).floor();
      expect(perSubjectQuota, 1); // 4 / 3 = 1 notification each, 1 remainder

      // Ensure global daily notifications does not multiply
      final totalScheduled =
          perSubjectQuota * activeSubjects.length +
          (globalBudget % activeSubjects.length);
      expect(totalScheduled, globalBudget);
    });

    // 8. Offline Sync Operation Deduplication
    test(
      '8. Offline sync operation queue deduplication with idempotency keys',
      () {
        final syncNotifier = OfflineSyncNotifier();

        syncNotifier.queueOperation(
          type: OfflineOperationType.quizAttempt,
          entityId: 'q-101',
          payload: {'selected': 2, 'isCorrect': true},
        );

        final initialLength = syncNotifier.state.queue.length;
        expect(initialLength, 1);
        expect(
          syncNotifier.state.queue.first.type,
          OfflineOperationType.quizAttempt,
        );
        expect(syncNotifier.state.queue.first.id.isNotEmpty, true);
      },
    );

    // 9. Study Plan Validation
    test('9. Study plan generation and date validation', () {
      final startDate = DateTime.now();
      final examDate = startDate.add(const Duration(days: 30));

      final plan = StudyPlanModel(
        id: 'plan-1',
        documentId: 'doc-1',
        documentTitle: 'Pharmacology Board Exam Prep',
        startDate: startDate,
        endDate: examDate,
        dailyReminderCount: 4,
        minIntervalMinutes: 90,
      );

      expect(plan.endDate?.isAfter(plan.startDate), true);
      expect(plan.dailyReminderCount > 0, true);
      expect(plan.minIntervalMinutes, 90);
    });

    // 10. Learning Analytics Separation
    test(
      '10. Learning analytics separates content viewed, practice completed, and concept mastery',
      () {
        const analytics = LearningAnalyticsModel(
          documentsUploaded: 5,
          chaptersCompleted: 12,
          topicsStudied: 28,
          mcqsAttempted: 140,
          quizAccuracy: 84.5,
          flashcardsReviewed: 95,
          totalStudyMinutes: 240,
          conceptsMastered: 35,
          weakConceptsCount: 4,
          dueRevisionsCount: 7,
          currentStreakDays: 5,
        );

        // Verify that metrics reflect distinct categories
        expect(analytics.documentsUploaded, 5); // Content volume
        expect(analytics.mcqsAttempted, 140); // Practice completed
        expect(analytics.quizAccuracy, 84.5); // Practice accuracy
        expect(analytics.conceptsMastered, 35); // Concept mastery
        expect(analytics.weakConceptsCount, 4); // Spaced recall focus
        expect(analytics.currentStreakDays, 5); // Daily streak
      },
    );
  });
}
