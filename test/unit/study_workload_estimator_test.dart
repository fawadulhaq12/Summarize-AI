import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_workload_estimator.dart';

void main() {
  group('StudyWorkloadEstimator Tests', () {
    const estimator = StudyWorkloadEstimator.standard;

    test('Small document (~10 pages / low word count) recommends 2-3 days', () {
      final rec = estimator.estimate(
        wordCount: 2500,
        pageCount: 10,
        topicCount: 4,
        learningModes: {LearningMode.quiz},
      );

      expect(rec.recommendedDays, inInclusiveRange(2, 3));
      expect(rec.reason, contains('2,500 words'));
      expect(rec.wordCount, 2500);
      expect(rec.pageCount, 10);
    });

    test('Medium document (~50-100 pages / ~20,000 words) recommends ~1 week', () {
      final rec = estimator.estimate(
        wordCount: 18000,
        pageCount: 65,
        topicCount: 8,
        learningModes: {LearningMode.quiz, LearningMode.flashcards},
      );

      expect(rec.recommendedDays, 7); // Snaps to 1 Week preset
      expect(rec.reason, contains('18,000 words'));
      expect(rec.isShortPeriod(2), isTrue); // 2 days is too short for a 7-day workload
      expect(rec.isShortPeriod(6), isFalse);
    });

    test('Larger document (several hundred pages) recommends 2-4 weeks', () {
      final rec = estimator.estimate(
        wordCount: 75000,
        pageCount: 250,
        topicCount: 16,
        learningModes: {LearningMode.quiz, LearningMode.summary},
      );

      expect(rec.recommendedDays, inInclusiveRange(14, 30));
      expect(rec.reason, contains('75,000 words'));
    });

    test('Very large document (1000 pages / ~250,000+ words) recommends 1 month or more', () {
      final rec = estimator.estimate(
        wordCount: 250000,
        pageCount: 1000,
        topicCount: 30,
        learningModes: {LearningMode.quiz, LearningMode.flashcards, LearningMode.keyPoints},
      );

      expect(rec.recommendedDays, greaterThanOrEqualTo(30));
      expect(rec.reason, contains('250,000 words'));
    });

    test('Configurable thresholds are respected', () {
      const customConfig = StudyWorkloadConfig(
        wordsPerStudyDay: 5000, // Faster pace
        minDays: 2,
        maxDays: 45,
      );
      const customEstimator = StudyWorkloadEstimator(config: customConfig);

      final rec = customEstimator.estimate(
        wordCount: 10000,
        pageCount: 35,
        topicCount: 4,
        learningModes: {LearningMode.quiz},
      );

      expect(rec.recommendedDays, inInclusiveRange(2, 4));
    });

    test('Inclusive date calculation from base date', () {
      final base = DateTime(2026, 10, 13);
      final rec = estimator.estimate(
        wordCount: 20000,
        pageCount: 70,
        baseDate: base,
      );

      expect(rec.startDate, DateTime(2026, 10, 13));
      // 7 days inclusive: Oct 13 to Oct 19
      expect(rec.endDate, DateTime(2026, 10, 13).add(Duration(days: rec.recommendedDays - 1)));
    });

    test('Fallback estimation when word count is missing but page count is present', () {
      final rec = estimator.estimate(
        pageCount: 80,
        topicCount: 6,
      );

      expect(rec.wordCount, greaterThan(0));
      expect(rec.pageCount, 80);
      expect(rec.recommendedDays, greaterThanOrEqualTo(5));
    });
  });

  group('StudyPlanModel Date Range & Semantics Tests', () {
    test('Backwards compatibility: legacy single date maps to effectiveStartDate and effectiveEndDate', () {
      final legacyDate = DateTime(2026, 10, 15);
      final plan = StudyPlanModel(
        id: 'legacy-1',
        date: legacyDate,
      );

      expect(plan.effectiveStartDate, legacyDate);
      expect(plan.effectiveEndDate, legacyDate);
      expect(plan.totalDays, 1);
    });

    test('Date range calculation: totalDays and totalPlanNotifications', () {
      final start = DateTime(2026, 10, 13);
      final end = DateTime(2026, 10, 26); // 14 days inclusive
      final plan = StudyPlanModel(
        id: 'range-1',
        startDate: start,
        endDate: end,
        maxNotifications: 6,
      );

      expect(plan.totalDays, 14);
      expect(plan.totalPlanNotifications, 84); // 6 * 14 = 84
    });

    test('Validation detects invalid end date before start date', () {
      final start = DateTime(2026, 10, 20);
      final end = DateTime(2026, 10, 15);
      final plan = StudyPlanModel(
        id: 'invalid-range',
        startDate: start,
        endDate: end,
      );

      expect(plan.isScheduleValid, isFalse);
      expect(plan.validationErrorMessage, contains('End date cannot be before start date'));
    });
  });
}
