import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/study_plan/domain/models/review_event_model.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_reminders.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_schedule_rules.dart';

void main() {
  const lead = Duration(minutes: 5);

  test('inclusive weekdays and exact minute window', () {
    final monday = DateTime(2030, 1, 7);
    expect(StudyPlanModel.weekdaysInRange(monday, monday.add(const Duration(days: 2))), {1, 2, 3});
    final saturday = DateTime(2030, 1, 12);
    expect(StudyPlanModel.weekdaysInRange(saturday, saturday), {6});
    final plan = StudyPlanModel(id: 'minutes', startDate: monday, endDate: monday,
      activeStartHour: 11, activeStartMinute: 3, activeEndHour: 17,
      intervalMinutes: 5, maxNotifications: 3, weekdays: const {1});
    expect(plan.windowDurationLabel, '5 hours 57 minutes');
    expect(StudyScheduleRules(DateTime(2030, 1, 6), lead).preview(plan).sessionCount, 3);
    expect(StudyScheduleRules(DateTime(2030, 1, 7, 17, 1), lead).remainingTodayMinutes(plan), 0);
  });

  test('coverage adjusts with selected format and summary length', () {
    const plan = StudyPlanModel(id: 'coverage', contentType: LearningMode.summary,
      topicIds: {'A': 'a', 'B': 'b'}, topicRequirements: {'A': 5, 'B': 2},
      selectedTopics: {'A', 'B'});
    expect(plan.requiredLearningSlots, 4);
    expect(plan.copyWith(summaryLength: 'Detailed').requiredLearningSlots, 2);
    expect(plan.copyWith(contentType: LearningMode.quiz).requiredLearningSlots, 7);
    expect(plan.copyWith(selectedTopics: {'A'}).requiredLearningSlots, 3);
  });

  test('adjacent short concepts share a summary while duplicate sections add no workload', () {
    const plan = StudyPlanModel(id: 'grouped', contentType: LearningMode.summary,
      topicIds: {'A': 'a', 'B': 'b', 'Duplicate': 'c', 'C': 'd'},
      topicRequirements: {'A': 1, 'B': 1, 'Duplicate': 0, 'C': 1},
      topicWordCounts: {'A': 30, 'B': 40, 'Duplicate': 20, 'C': 50},
      selectedTopics: {'A', 'B', 'Duplicate', 'C'});
    expect(plan.requiredLearningSlots, 2);
    expect(plan.copyWith(summaryLength: 'Medium').requiredLearningSlots, 1);
    expect(plan.copyWith(contentType: LearningMode.quiz).requiredLearningSlots, 3);
  });

  test('account quiet hours and daily cap bound delivery independently per day', () {
    final day = DateTime(2030, 2, 3);
    final next = DateTime(2030, 2, 4);
    final schedule = StudySchedulePreview(slotsByDay: {
      day: [DateTime(2030, 2, 3, 8), DateTime(2030, 2, 3, 12), DateTime(2030, 2, 3, 21)],
      next: [DateTime(2030, 2, 4, 8), DateTime(2030, 2, 4, 13)],
    });
    expect(schedule.deliveryUpperBound(enabled: true, quietStart: 20 * 60, quietEnd: 9 * 60, dailyLimit: 1), 2);
    expect(schedule.deliveryUpperBound(enabled: false), 0);
    expect(schedule.sessionCount, 5);
  });

  for (final (date, duration) in [
    (DateTime(2028, 2, 29), 1),
    (DateTime(2030, 12, 31), 1),
    (DateTime(2027, 3, 13), 3),
    (DateTime(2032, 1, 28), 7),
    (DateTime(2036, 2, 28), 30),
  ]) {
    test(
      '${date.toIso8601String()} includes exactly $duration calendar days',
      () {
        final end = StudyScheduleRules.endForDuration(date, duration);
        final rules = StudyScheduleRules(
          StudyScheduleRules.day(date, -1),
          lead,
        );
        final weekdays = {date.weekday, end.weekday};
        final plan = StudyPlanModel(
          id: 'calendar',
          startDate: date,
          endDate: end,
          weekdays: weekdays,
          activeStartHour: 21,
          activeEndHour: 23,
          activeEndMinute: 59,
          maxNotifications: 2,
          contentType: LearningMode.keyPoints,
        );
        final slots = rules.futureSlots(plan);
        expect(plan.totalDays, duration);
        expect(rules.dateError(plan), isNull);
        expect(rules.windowError(plan), isNull);
        expect(slots.length, 2 * plan.selectedStudyDays);
        expect(slots.toSet(), hasLength(slots.length));
        for (final stamp in slots) {
          final day = StudyScheduleRules.day(stamp);
          expect(day.isBefore(date) || day.isAfter(end), isFalse);
          expect(weekdays, contains(day.weekday));
        }
        if (duration == 1) {
          expect(end, date);
          expect(slots.map(StudyScheduleRules.day).toSet(), {date});
        }
      },
    );
  }

  for (final (now, startMinute, endMinute, count, valid) in [
    (DateTime(2028, 2, 29, 23, 30), 36, 59, 2, true),
    (DateTime(2031, 12, 31, 23, 30), 36, 59, 3, false),
    (DateTime(2033, 6, 20, 23, 30), 35, 59, 1, false),
    (DateTime(2034, 8, 3, 23, 45), 51, 59, 1, false),
  ]) {
    test('remaining time on $now with $count notifications', () {
      final rules = StudyScheduleRules(now, lead);
      final plan = StudyPlanModel(
        id: 'tonight',
        startDate: rules.today,
        endDate: rules.today,
        activeStartHour: 23,
        activeStartMinute: startMinute,
        activeEndHour: 23,
        activeEndMinute: endMinute,
        maxNotifications: count,
      );
      final issue = rules.dateError(plan) ?? rules.windowError(plan);
      if (valid) {
        expect(issue, isNull);
        expect(rules.futureSlots(plan), hasLength(count));
      } else if (startMinute == 36) {
        final preview = rules.preview(plan);
        expect(preview.sessionCount, 2);
        expect(preview.needsConfirmation(plan), isTrue);
        expect(
          rules.windowError(plan.copyWith(confirmedSlots: preview.timestamps)),
          isNull,
        );
      } else {
        expect(issue, contains('tomorrow'));
      }
      final tomorrow = StudyScheduleRules.day(rules.today, 1);
      expect(
        rules.allowsDate(StudyScheduleRules.day(rules.today, -1)),
        isFalse,
      );
      expect(rules.allowsDate(rules.today), isTrue);
      expect(
        rules.allowsTime(
          plan.copyWith(startDate: tomorrow, endDate: tomorrow),
          60,
          isStart: true,
        ),
        isTrue,
      );
    });
  }

  test('a multi-day plan can include today even when only later days fit', () {
    final rules = StudyScheduleRules(DateTime(2032, 12, 31, 23, 58), lead);
    final today = rules.today;
    final tomorrow = StudyScheduleRules.day(today, 1);
    final end = StudyScheduleRules.day(today, 2);
    final plan = StudyPlanModel(
      id: 'recurring',
      startDate: today,
      endDate: end,
      activeStartHour: 0,
      activeEndHour: 0,
      activeEndMinute: 4,
      intervalMinutes: 2,
      maxNotifications: 2,
    );
    expect(rules.dateError(plan), isNull);
    final preview = rules.preview(plan);
    expect(preview.needsConfirmation(plan), isTrue);
    expect(
      rules.windowError(plan.copyWith(confirmedSlots: preview.timestamps)),
      isNull,
    );
    expect(rules.futureSlots(plan), [
      DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 0, 4),
      DateTime(end.year, end.month, end.day, 0, 2),
      DateTime(end.year, end.month, end.day, 0, 4),
    ]);
    expect(plan.effectiveStartDate, today);
    expect(plan.effectiveEndDate, end);
  });

  test('the preview rejects a future time that does not exist in the zone', () {
    final date = DateTime(2031, 3, 9);
    final rules = StudyScheduleRules(
      StudyScheduleRules.day(date, -1),
      lead,
      resolveTimestamp: (date, minute) => minute >= 120 && minute < 180
          ? null
          : DateTime(
              date.year,
              date.month,
              date.day,
              minute ~/ 60,
              minute % 60,
            ),
    );
    final plan = StudyPlanModel(
      id: 'clock-gap',
      startDate: date,
      endDate: date,
      activeStartHour: 1,
      activeEndHour: 2,
      activeEndMinute: 30,
      maxNotifications: 1,
    );
    expect(rules.allowsTime(plan, 150, isStart: false), isFalse);
    expect(rules.windowError(plan), isNotNull);
  });

  test('Android receives the original plan calendar day expiration', () {
    final expiry = DateTime.utc(2035, 8, 1, 18, 15);
    final event = ReviewEventModel(
      id: 'study-session',
      planId: 'study',
      documentId: 'source',
      documentTitle: 'Notes',
      mode: LearningMode.summary,
      scheduledDateTime: expiry.subtract(const Duration(minutes: 1)),
      reminderExpiresAt: expiry,
    );
    expect(StudyReminders.expiration(event), expiry);
  });
}
