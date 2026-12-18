import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';

void main() {
  test('legacy single date maps to an inclusive one-day period', () {
    final date = DateTime(2026, 10, 15);
    final plan = StudyPlanModel(id: 'legacy', date: date);
    expect(plan.effectiveStartDate, date);
    expect(plan.effectiveEndDate, date);
    expect(plan.totalDays, 1);
  });

  test('date range counts both dates and the requested daily maximum', () {
    final plan = StudyPlanModel(
      id: 'range',
      startDate: DateTime(2026, 10, 13),
      endDate: DateTime(2026, 10, 26),
      maxNotifications: 6,
    );
    expect(plan.totalDays, 14);
    expect(plan.totalPlanNotifications, 84);
  });

  test('an end date before the start date invalidates the schedule', () {
    final plan = StudyPlanModel(
      id: 'invalid-range',
      startDate: DateTime(2026, 10, 20),
      endDate: DateTime(2026, 10, 15),
    );
    expect(plan.isScheduleValid, isFalse);
    expect(
      plan.validationErrorMessage,
      contains('End date cannot be before start date'),
    );
  });
}
