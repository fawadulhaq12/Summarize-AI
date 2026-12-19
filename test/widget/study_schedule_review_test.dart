import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_spacing.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/core/widgets/app_card.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/domain/services/study_schedule_rules.dart';
import 'package:summarizeai/features/study_plan/presentation/widgets/study_schedule_review.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

void main() {
  for (final (width, scale, dark, mode, quantity, total) in [
    (320.0, 1.0, false, LearningMode.quiz, '5 MCQs', '20'),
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
        expect(card, findsOneWidget);
        Finder inCard(String value) =>
            find.descendant(of: card, matching: find.text(value));
        final rect = tester.getRect(card);
        expect(rect.left, AppSpacing.lg);
        expect(rect.right, width - AppSpacing.lg);
        expect(find.text('Review Study Plan'), findsOneWidget);
        expect(inCard(longTitle), findsOneWidget);
        expect(inCard('PDF · ${mode.label}'), findsOneWidget);
        expect(inCard('Planned reminders'), findsOneWidget);
        expect(inCard('Total learning items'), findsOneWidget);
        expect(inCard(total), sameDay ? findsNWidgets(2) : findsOneWidget);
        expect(
          inCard(sameDay ? '2' : '4'),
          sameDay ? findsNWidgets(2) : findsOneWidget,
        );
        final dateText = sameDay
            ? 'Dec 31, 2031'
            : 'Dec 31, 2031 – Jan 1, 2032';
        expect(inCard(dateText), findsOneWidget);
        expect(
          inCard(
            sameDay
                ? '1 calendar day · 1 scheduled day'
                : '2 calendar days · 2 scheduled days',
          ),
          findsOneWidget,
        );
        expect(inCard('9:00 AM – 2:00 PM'), findsOneWidget);
        expect(inCard('2 planned · max 2'), findsOneWidget);
        expect(inCard('First scheduled reminder'), findsOneWidget);
        expect(inCard('Dec 31, 2031 · 11:30 AM'), findsOneWidget);
        expect(inCard('At least 2 hours apart'), findsNothing);
        expect(inCard(quantity), findsNothing);
        expect(inCard('Hard'), findsNothing);
        expect(find.byTooltip('Edit study plan'), findsOneWidget);
        await tester.tap(find.byTooltip('Edit study plan'));
        await tester.pumpAndSettle();
        for (final option in [
          'Study material',
          'Learning format',
          'Study dates and days',
          'Daily time window',
          'Reminder frequency',
          'Content settings',
        ]) {
          expect(
            find.widgetWithText(PopupMenuItem<int>, option),
            findsOneWidget,
          );
        }
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        final create = find.widgetWithText(AppButton, 'Create Study Plan');
        final back = find.widgetWithText(AppButton, 'Back');
        final createRect = tester.getRect(create);
        final backRect = tester.getRect(back);
        expect(tester.widget<AppButton>(create).onPressed, isNotNull);
        final details = inCard('View Schedule Details');
        await tester.ensureVisible(details);
        await tester.tap(details);
        await tester.pumpAndSettle();
        expect(inCard('At least 2 hours apart'), findsOneWidget);
        expect(inCard(quantity), findsOneWidget);
        expect(inCard('4 selected sections'), findsOneWidget);
        expect(inCard(sameDay ? 'Wed' : 'Wed, Thu'), findsOneWidget);
        expect(
          inCard('Hard'),
          mode == LearningMode.quiz ? findsOneWidget : findsNothing,
        );
        expect(
          inCard('Multiple-Answer Multiple Choice'),
          mode == LearningMode.quiz ? findsOneWidget : findsNothing,
        );
        expect(inCard('Detailed'), sameDay ? findsOneWidget : findsNothing);
        expect(inCard('Slide 4: Orbital motion · 2 sections'), findsOneWidget);
        expect(
          inCard(
            'Section 6 · A discussion of the race between orbital periods',
          ),
          findsOneWidget,
        );
        expect(inCard('Terminology'), findsOneWidget);
        expect(find.text(topics.first), findsNothing);
        final last = inCard(
          sameDay
              ? 'Dec 31, 2031 · 11:30 AM, 2:00 PM'
              : 'Jan 1, 2032 · 11:30 AM, 2:00 PM',
        );
        await tester.ensureVisible(last);
        await tester.pumpAndSettle();
        expect(tester.getRect(last).bottom, lessThanOrEqualTo(createRect.top));
        final reminders = find.widgetWithText(
          SwitchListTile,
          'Study reminders',
        );
        await tester.ensureVisible(reminders);
        await tester.tap(reminders);
        await tester.pumpAndSettle();
        expect(container.read(provider).notificationsEnabled, isFalse);
        expect(container.read(provider).selectedTopics, topics.toSet());
        expect(tester.getRect(create), createRect);
        expect(tester.getRect(back), backRect);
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
                child: StudyScheduleReview(
                  plan: plan,
                  preview: preview,
                  coverageDetails: const Text('Verified coverage details'),
                ),
              ),
            ),
          ),
        );
        expect(find.text('3 calendar days · 2 scheduled days'), findsOneWidget);
        expect(find.text('1–2 planned · max 3'), findsOneWidget);
        expect(find.text('PPTX · Flashcards'), findsOneWidget);
        expect(find.text('May 6, 2032 · 10:00 AM'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        expect(find.text('Verified coverage details'), findsNothing);
        await tester.ensureVisible(find.text('View Schedule Details'));
        await tester.tap(find.text('View Schedule Details'));
        await tester.pumpAndSettle();
        expect(find.text('Verified coverage details'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
