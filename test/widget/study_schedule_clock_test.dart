import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_schedule_rules.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import 'package:summarizeai/features/study_plan/presentation/widgets/app_calendar.dart';
import 'package:summarizeai/features/study_plan/presentation/widgets/study_time_picker.dart';

void main() {
  final today = DateTime(2026, 12, 10);
  final tomorrow = DateTime(2026, 12, 11);
  const lead = Duration(minutes: 5);

  testWidgets('calendar disables yesterday and allows today and tomorrow', (
    tester,
  ) async {
    final chosen = <DateTime>[];
    final rules = StudyScheduleRules(DateTime(2026, 12, 10, 17, 25), lead);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 560,
              child: SingleChildScrollView(
                child: AppCalendar(
                  firstDate: rules.today,
                  lastDate: StudyScheduleRules.day(rules.today, 365),
                  selectableDay: rules.allowsDate,
                  currentDate: rules.today,
                  onDateChanged: chosen.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('9').first);
    expect(chosen, isEmpty);
    await tester.tap(find.text('10').first);
    await tester.tap(find.text('11').first);
    expect(chosen, [today, tomorrow]);
  });

  testWidgets(
    'time dialog disables current and past minutes and updates while open',
    (tester) async {
      var now = DateTime(2026, 12, 10, 17, 25);
      final plan = StudyPlanModel(id: 'test', startDate: today, endDate: today);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyClockProvider.overrideWithValue(() => now)],
          child: MaterialApp(
            home: Scaffold(
              body: StudyTimePicker(
                plan: plan,
                isStart: true,
                initialTime: const TimeOfDay(hour: 17, minute: 24),
              ),
            ),
          ),
        ),
      );
      final ok = find.widgetWithText(TextButton, 'OK');
      for (final minute in [24, 25, 26]) {
        final choice = find.byKey(ValueKey('study-Minute-$minute'));
        expect(tester.widget<TextButton>(choice).onPressed, isNull);
        await tester.tap(choice);
        expect(tester.widget<TextButton>(ok).onPressed, isNull);
      }
      final future = find.byKey(const ValueKey('study-Minute-31'));
      final scrollable = find.descendant(
        of: find.byKey(const ValueKey('study-time-Minute')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(future, 96, scrollable: scrollable);
      await tester.tap(future);
      await tester.pump();
      expect(tester.widget<TextButton>(ok).onPressed, isNotNull);
      now = DateTime(2026, 12, 10, 17, 26);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.widget<TextButton>(ok).onPressed, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'resuming and returning to today revalidate the unchanged selection',
    (tester) async {
      var now = DateTime(2026, 12, 10, 17, 25);
      final providers = ProviderContainer(
        overrides: [studyClockProvider.overrideWithValue(() => now)],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: providers,
          child: const MaterialApp(home: StudyPlanSetupScreen(initialStep: 3)),
        ),
      );
      final notifier = providers.read(
        studyPlanSetupNotifierProvider(null).notifier,
      );
      notifier.setDateRange(tomorrow, tomorrow);
      notifier.setActiveHours(
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
      );
      await tester.pumpAndSettle();
      final next = find.widgetWithText(ElevatedButton, 'Continue');
      expect(tester.widget<ElevatedButton>(next).onPressed, isNotNull);
      notifier.setDateRange(today, today);
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
      notifier.setActiveHours(
        startHour: 18,
        startMinute: 0,
        endHour: 21,
        endMinute: 0,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(next).onPressed, isNotNull);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = DateTime(2026, 12, 11, 0, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(next).onPressed, isNull);
      expect(
        providers.read(studyPlanSetupNotifierProvider(null)).startDate,
        today,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      providers.dispose();
    },
  );

  testWidgets('23:00 hour remains selectable while some minutes still fit', (
    tester,
  ) async {
    var now = DateTime(2031, 12, 31, 23, 16);
    final date = StudyScheduleRules.day(now);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyClockProvider.overrideWithValue(() => now)],
        child: MaterialApp(
          home: Scaffold(
            body: StudyTimePicker(
              plan: StudyPlanModel(id: 'late', startDate: date, endDate: date),
              isStart: true,
              initialTime: const TimeOfDay(hour: 23, minute: 24),
            ),
          ),
        ),
      ),
    );
    final hour = find.byKey(const ValueKey('study-Hour-23'));
    final ok = find.widgetWithText(TextButton, 'OK');
    expect(tester.widget<TextButton>(hour).onPressed, isNotNull);
    expect(tester.widget<TextButton>(ok).onPressed, isNotNull);
    now = DateTime(2031, 12, 31, 23, 54);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<TextButton>(hour).onPressed, isNull);
    expect(tester.widget<TextButton>(ok).onPressed, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('duration presets preserve the selected start date at midnight', (
    tester,
  ) async {
    final now = DateTime(2028, 2, 29, 23, 58);
    final start = StudyScheduleRules.day(now, 1);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyClockProvider.overrideWithValue(() => now)],
        child: const MaterialApp(home: StudyPlanSetupScreen(initialStep: 2)),
      ),
    );
    final providers = ProviderScope.containerOf(
      tester.element(find.byType(StudyPlanSetupScreen)),
    );
    final provider = studyPlanSetupNotifierProvider(null);
    providers.read(provider.notifier).setDateRange(
      start,
      StudyScheduleRules.endForDuration(start, 11),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('1 Week'));
    await tester.pumpAndSettle();
    expect(providers.read(provider).effectiveStartDate, start);
    await tester.tap(find.textContaining('1 Day'));
    await tester.pumpAndSettle();
    final plan = providers.read(provider);
    expect(plan.effectiveStartDate, start);
    expect(plan.effectiveEndDate, start);
    expect(plan.totalDays, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
    'remaining time must fit all same-day sessions and tomorrow allows earlier times',
    () {
      final rules = StudyScheduleRules(DateTime(2026, 12, 10, 17, 25), lead);
      final plan = StudyPlanModel(
        id: 'test',
        startDate: today,
        endDate: today,
        activeStartHour: 17,
        activeStartMinute: 31,
        activeEndHour: 18,
        intervalMinutes: 10,
        maxNotifications: 2,
      );
      expect(rules.futureSlots(plan), hasLength(2));
      expect(rules.windowError(plan), isNull);
      final partial = plan.copyWith(maxNotifications: 3);
      expect(rules.preview(partial).needsConfirmation(partial), isTrue);
      expect(
        rules.allowsTime(
          plan.copyWith(startDate: tomorrow, endDate: tomorrow),
          9 * 60,
          isStart: true,
        ),
        isTrue,
      );
    },
  );
}
