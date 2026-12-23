import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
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

  for (final (width, dark) in [(320.0, false), (430.0, true)]) {
    testWidgets(
      'Study time shows precise duration and timeline at ${width.toInt()} px',
      (tester) async {
        tester.view.physicalSize = Size(width, 710);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [studyClockProvider.overrideWithValue(() => today)],
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              home: const StudyPlanSetupScreen(initialStep: 3),
            ),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(StudyPlanSetupScreen)),
        );
        final draft = studyPlanSetupNotifierProvider(null);
        container.read(draft.notifier)
          ..setDateRange(tomorrow, tomorrow)
          ..setActiveHours(
            startHour: 11,
            startMinute: 3,
            endHour: 17,
            endMinute: 0,
          );
        await tester.pumpAndSettle();
        expect(find.text('Study time'), findsOneWidget);
        expect(find.byTooltip('Back'), findsOneWidget);
        expect(find.text('5 hours 57 minutes'), findsOneWidget);
        final track = tester.getRect(
          find.byKey(const ValueKey('study-time-timeline-track')),
        );
        final range = tester.getRect(
          find.byKey(const ValueKey('study-time-timeline-window')),
        );
        expect(range.left - track.left, closeTo(track.width * 663 / 1440, .01));
        expect(range.width, closeTo(track.width * 357 / 1440, .01));

        await tester.tap(find.text('Start time'));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Set start time'), findsOneWidget);

        FixedExtentScrollController wheel(String unit) => tester
            .widget<CupertinoPicker>(find.byKey(ValueKey('study-time-$unit')))
            .scrollController!;

        wheel('Hour').jumpToItem(11);
        wheel('Minute').jumpToItem(59);
        await tester.pumpAndSettle();
        await tester.tap(find.text('PM'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Set time'));
        await tester.pumpAndSettle();
        expect(container.read(draft).activeStartHour, 12);
        expect(container.read(draft).activeStartMinute, 59);
        expect(find.text('4 hours 1 minute'), findsOneWidget);

        await tester.tap(find.text('Start time'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('AM'));
        await tester.tap(find.byTooltip('Close time picker'));
        await tester.pumpAndSettle();
        expect(container.read(draft).activeStartHour, 12);

        await tester.tap(find.text('Start time'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('AM'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Set time'));
        await tester.pumpAndSettle();
        expect(container.read(draft).activeStartHour, 0);
        expect(container.read(draft).activeStartMinute, 59);

        await tester.tap(find.text('End time'));
        await tester.pumpAndSettle();
        expect(find.text('Set end time'), findsOneWidget);
        wheel('Hour').jumpToItem(11);
        wheel('Minute').jumpToItem(59);
        await tester.pumpAndSettle();
        await tester.tap(find.text('AM'));
        await tester.pumpAndSettle();
        final set = find.widgetWithText(FilledButton, 'Set time');
        expect(tester.widget<FilledButton>(set).onPressed, isNull);
        expect(
          find.textContaining('End time must be after start time.'),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip('Close time picker'));
        await tester.pumpAndSettle();
        expect(container.read(draft).activeEndHour, 17);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('calendar disables yesterday and allows today and tomorrow', (
    tester,
  ) async {
    final chosen = <DateTime>[];
    final rules = StudyScheduleRules(DateTime(2026, 12, 10, 17, 25));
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
    'past choices are disabled and next-minute availability updates in the open picker',
    (tester) async {
      var now = DateTime(2026, 12, 10, 17, 25);
      final plan = StudyPlanModel(
        id: 'test',
        startDate: today,
        endDate: today,
        activeEndHour: 18,
      );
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
      final confirm = find.widgetWithText(FilledButton, 'Set time');
      final minutes = tester
          .widget<CupertinoPicker>(
            find.byKey(const ValueKey('study-time-Minute')),
          )
          .scrollController!;
      for (final minute in [24, 25, 26, 31]) {
        minutes.jumpToItem(minute);
        await tester.pumpAndSettle();
        expect(tester.widget<FilledButton>(confirm).onPressed != null, minute > 25);
      }
      now = DateTime(2026, 12, 10, 17, 31);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      minutes.jumpToItem(32);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      now = DateTime(2026, 12, 10, 18);
      await tester.pump(const Duration(seconds: 2));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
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
      final next = find.widgetWithText(FilledButton, 'Continue');
      expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
      notifier.setDateRange(today, today);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
      notifier.setActiveHours(
        startHour: 18,
        startMinute: 0,
        endHour: 21,
        endMinute: 0,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(next).onPressed, isNotNull);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = DateTime(2026, 12, 11, 0, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(next).onPressed, isNull);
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
              plan: StudyPlanModel(
                id: 'late',
                startDate: date,
                endDate: date,
                activeEndHour: 23,
                activeEndMinute: 59,
              ),
              isStart: true,
              initialTime: const TimeOfDay(hour: 23, minute: 24),
            ),
          ),
        ),
      ),
    );
    final confirm = find.widgetWithText(FilledButton, 'Set time');
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    now = DateTime(2031, 12, 31, 23, 59);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(find.textContaining('select tomorrow'), findsOneWidget);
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
    providers
        .read(provider.notifier)
        .setDateRange(start, StudyScheduleRules.endForDuration(start, 11));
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
      final rules = StudyScheduleRules(DateTime(2026, 12, 10, 17, 25));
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
      final partial = plan.copyWith(maxNotifications: 4);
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
