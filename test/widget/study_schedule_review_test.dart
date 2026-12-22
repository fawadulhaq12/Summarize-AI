import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/widgets/app_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/data/repositories/api_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/data/repositories/mock_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_schedule_rules.dart';
import 'package:summarizeai/features/study_plan/presentation/widgets/study_schedule_review.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

void main() {
  testWidgets(
    'save dialog blocks repeat submissions and dismisses on failure',
    (tester) async {
      final repo = _SlowStudyPlanRepository();
      final provider = studyPlanSetupNotifierProvider(null);
      final date = DateTime(2031, 12, 31);
      SharedPreferences.setMockInitialValues({
        'settings_notifications_enabled': false,
      });
      final storage = await StorageService.init();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            studyPlanRepositoryProvider.overrideWithValue(repo),
            studyClockProvider.overrideWithValue(() => DateTime(2031, 12, 28)),
            storageServiceProvider.overrideWithValue(storage),
          ],
          child: const MaterialApp(home: StudyPlanSetupScreen(initialStep: 6)),
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(StudyPlanSetupScreen)),
      );
      container.read(provider.notifier)
        ..setDocument(
          id: 'source',
          title: 'Test study material',
          topics: ['Selected text'],
        )
        ..selectContentType(LearningMode.summary)
        ..setDateRange(date, date);
      await tester.pumpAndSettle();

      final create = find.text('Create Study Plan').last;
      final createCenter = tester.getCenter(create);
      await tester.tap(create);
      await tester.pump();
      expect(find.text('Creating plan…'), findsOneWidget);
      await tester.tapAt(createCenter);
      await tester.pump();
      expect(repo.saves, 1);
      repo.saveResult.completeError(
        const StudyPlanRequestException('Connection interrupted.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Creating plan…'), findsNothing);
      expect(find.text('Connection interrupted.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    },
  );
  for (final (width, scale, dark, mode, quantity, _) in [
    (320.0, 1.0, false, LearningMode.quiz, '1 MCQ', '4'),
    (360.0, 1.3, true, LearningMode.flashcards, '8 flashcards', '32'),
    (390.0, 1.0, false, LearningMode.summary, '1 summary portion', '2'),
    (430.0, 1.6, true, LearningMode.keyPoints, '5 key points', '20'),
  ]) {
    testWidgets(
      '$mode preview remains aligned at $width px and $scale text scale',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 760);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final start = DateTime(2031, 12, 31);
        final sameDay = mode == LearningMode.summary;
        final end = sameDay ? start : DateTime(2032, 1, 1);
        final longTitle =
            '${List.filled(4, 'Course notes on eclipses and orbital mechanics').join(' ')}.pdf';
        const topics = [
          'Slide 4: Orbital motion · 4 — Slide 4: Orbital motion and alignment',
          'Slide 4: Orbital motion · 5 — An additional worked example',
          'Section · 6 — A discussion of the race between orbital periods',
          'Terminology',
        ];
        final provider = studyPlanSetupNotifierProvider(null);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              studyClockProvider.overrideWithValue(
                () => DateTime(2031, 12, 28, 6),
              ),
            ],
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const StudyPlanSetupScreen(initialStep: 6),
            ),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(StudyPlanSetupScreen)),
        );
        final notifier = container.read(provider.notifier);
        notifier
          ..setDocument(id: 'source', title: longTitle, topics: topics)
          ..selectContentType(mode)
          ..setDateRange(start, end)
          ..setMaxNotifications(2)
          ..setCustomIntervalUnit(StudyIntervalUnit.hours)
          ..setCustomIntervalInput('2')
          ..setQuizDifficulty('Hard')
          ..setQuizQuestionType('Multiple-Answer Multiple Choice')
          ..setFlashcardCount(8)
          ..setSummaryLength('Detailed');
        if (sameDay) {
          for (final weekday in {
            1,
            2,
            3,
            4,
            5,
            6,
            7,
          }.difference({start.weekday})) {
            notifier.toggleWeekday(weekday);
          }
        }
        await tester.pumpAndSettle();

        final card = find.byType(AppCard);
        expect(card, findsNWidgets(2));
        Finder inCard(String value) =>
            find.descendant(of: card, matching: find.text(value));
        final rect = tester.getRect(card.first);
        expect(rect.left, 16);
        expect(rect.right, width - 16);
        expect(find.text('Review your plan'), findsOneWidget);
        expect(
          inCard(longTitle.substring(0, longTitle.length - 4)),
          findsOneWidget,
        );
        expect(
          inCard(
            'PDF · ${mode == LearningMode.keyPoints ? 'Key points' : mode.label}',
          ),
          findsOneWidget,
        );
        expect(
          inCard(mode == LearningMode.summary ? '1 summary' : quantity),
          findsOneWidget,
        );
        expect(inCard('Review opportunities'), findsNothing);
        expect(inCard('View Schedule Details'), findsNothing);
        expect(inCard('9:00 AM – 2:00 PM'), findsOneWidget);
        expect(inCard('First reminder'), findsOneWidget);
        expect(inCard('11:30 AM'), findsOneWidget);
        final create = find.widgetWithText(FilledButton, 'Create Study Plan');
        expect(tester.widget<FilledButton>(create).onPressed, isNotNull);
        expect(find.widgetWithText(FilledButton, 'Back'), findsNothing);

        final selected = inCard('4 selected sections');
        await tester.ensureVisible(selected);
        await tester.tap(selected);
        await tester.pumpAndSettle();
        expect(find.text('Selected sections'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Terminology'),
          160,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Terminology'), findsOneWidget);
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        final reminders = inCard(
          sameDay ? 'View all 2 reminders' : 'View all 4 reminders',
        );
        await tester.ensureVisible(reminders);
        await tester.tap(reminders);
        await tester.pumpAndSettle();
        expect(find.text('Reminder times'), findsOneWidget);
        expect(
          find.text(sameDay ? '2 reminders' : '4 reminders'),
          findsOneWidget,
        );
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        final toggle = find.widgetWithText(SwitchListTile, 'Study reminders');
        await tester.ensureVisible(toggle);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(container.read(provider).notificationsEnabled, isFalse);
        expect(container.read(provider).selectedTopics, topics.toSet());
        expect(tester.takeException(), isNull);
        if (mode == LearningMode.quiz) {
          final edit = find.byTooltip('Edit study plan');
          await tester.ensureVisible(edit);
          await tester.tap(edit);
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(PopupMenuItem<int>, 'Daily time window'),
          );
          await tester.pumpAndSettle();
          expect(find.text('Step 4 of 7'), findsOneWidget);
          expect(container.read(provider).selectedTopics, topics.toSet());
          expect(container.read(provider).intervalMinutes, 120);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('shows each selected slide once and orders session times', (
    tester,
  ) async {
    const topics = [
      'Slide 3: Orbital motion · 3 — Core definition',
      'Slide 3: Orbital motion · 4 — A worked example',
      'Slide 5: Eclipses · 5 — Required alignment',
    ];
    final plan = StudyPlanModel(
      id: 'slides',
      fileName: 'Astronomy.pptx',
      contentType: LearningMode.keyPoints,
      selectedTopics: topics.toSet(),
      availableTopics: topics,
      notificationsEnabled: false,
    );
    final day = DateTime(2032, 5, 6);
    final preview = StudySchedulePreview(
      slotsByDay: {
        day: [DateTime(2032, 5, 6, 10), DateTime(2032, 5, 6, 9)],
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StudyScheduleReview(plan: plan, preview: preview),
          ),
        ),
      ),
    );
    await tester.tap(find.text('2 selected slides'));
    await tester.pumpAndSettle();
    expect(find.text('Selected slides'), findsOneWidget);
    expect(find.text('Orbital motion'), findsOneWidget);
    expect(find.text('Eclipses'), findsOneWidget);
    expect(find.text('01'), findsOneWidget);
    expect(find.text('02'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final times = find.text('View all 2 study sessions');
    await tester.ensureVisible(times);
    await tester.tap(times);
    await tester.pumpAndSettle();
    expect(find.text('Study session times'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Last'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('9:00 AM')).dy,
      lessThan(tester.getTopLeft(find.text('10:00 AM')).dy),
    );
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(plan.selectedTopics, topics.toSet());
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'calendar span and scheduled days differ in ${dark ? 'dark' : 'light'} theme',
      (tester) async {
        final day = DateTime(2032, 5, 5);
        final following = day.add(const Duration(days: 1));
        final end = day.add(const Duration(days: 2));
        final plan = StudyPlanModel(
          id: 'review',
          fileName: 'lecture.pptx',
          contentType: LearningMode.flashcards,
          startDate: day,
          endDate: end,
          maxNotifications: 3,
          flashcardCount: 4,
        );
        final preview = StudySchedulePreview(
          slotsByDay: {
            day: [],
            following: [DateTime(2032, 5, 6, 10)],
            end: [DateTime(2032, 5, 7, 10), DateTime(2032, 5, 7, 11)],
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: StudyScheduleReview(plan: plan, preview: preview),
              ),
            ),
          ),
        );
        expect(find.text('PPTX · Flashcards'), findsOneWidget);
        expect(find.text('Thu, 6 May 2032 · 10:00 AM'), findsOneWidget);
        expect(find.text('4 flashcards'), findsOneWidget);
        expect(find.text('View Schedule Details'), findsNothing);
        await tester.ensureVisible(find.text('View all 3 reminders'));
        await tester.tap(find.text('View all 3 reminders'));
        await tester.pumpAndSettle();
        expect(find.text('3 reminders'), findsOneWidget);
        expect(find.text('Thursday, 6 May 2032'), findsOneWidget);
        expect(find.text('Friday, 7 May 2032'), findsOneWidget);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }
}

class _SlowStudyPlanRepository extends MockStudyPlanRepository {
  final saveResult = Completer<void>();
  int saves = 0;

  @override
  Future<void> saveStudyPlan(StudyPlanModel plan) {
    saves++;
    return saveResult.future;
  }
}
