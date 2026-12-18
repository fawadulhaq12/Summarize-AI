import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_spacing.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/core/widgets/app_card.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

void main() {
  for (final (width, scale, dark, mode, quantity, total) in [
    (320.0, 1.0, false, LearningMode.quiz, '5 MCQs', '20 MCQs'),
    (
      360.0,
      1.3,
      true,
      LearningMode.flashcards,
      '8 flashcards',
      '32 flashcards',
    ),
    (
      390.0,
      1.0,
      false,
      LearningMode.summary,
      '1 summary portion',
      '2 summary portions',
    ),
    (430.0, 1.6, true, LearningMode.keyPoints, '5 key points', '20 key points'),
  ]) {
    testWidgets(
      '$mode preview remains aligned at $width px and $scale text scale',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 900);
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

        Finder card(String heading) => find.ancestor(
          of: find.text(heading),
          matching: find.byType(AppCard),
        );
        Finder inCard(Finder parent, String value) =>
            find.descendant(of: parent, matching: find.text(value));
        final overview = card('Study Plan Overview');
        final schedule = card('Study Schedule');
        final settings = card('Content Settings');
        final first = tester.getRect(overview);
        final second = tester.getRect(schedule);
        final third = tester.getRect(settings);
        expect(first.left, AppSpacing.lg);
        expect(first.right, width - AppSpacing.lg);
        expect(second.left, first.left);
        expect(second.right, first.right);
        expect(third.left, first.left);
        expect(third.right, first.right);
        expect(second.top, greaterThan(first.bottom));
        expect(third.top, greaterThan(second.bottom));
        expect(find.text('Schedule Preview'), findsOneWidget);
        final dateText = sameDay
            ? 'Dec 31, 2031'
            : 'Dec 31, 2031 – Jan 1, 2032';
        expect(inCard(overview, dateText), findsOneWidget);
        expect(inCard(overview, sameDay ? '1 day' : '2 days'), findsOneWidget);
        expect(inCard(overview, mode.label), findsOneWidget);
        expect(inCard(overview, longTitle), findsOneWidget);
        expect(
          tester.getSize(inCard(overview, longTitle)).width,
          greaterThan(first.width * 0.75),
        );
        expect(
          inCard(schedule, sameDay ? '2 future sessions' : '4 future sessions'),
          findsOneWidget,
        );
        expect(inCard(schedule, sameDay ? 'Wed' : 'Every day'), findsOneWidget);
        expect(inCard(schedule, '9:00 AM – 2:00 PM'), findsOneWidget);
        expect(inCard(schedule, 'At least 2 hours apart'), findsOneWidget);
        expect(inCard(schedule, 'Max 2 per day'), findsOneWidget);
        expect(inCard(settings, quantity), findsOneWidget);
        expect(inCard(settings, total), findsOneWidget);
        expect(inCard(settings, 'Hard'), findsNothing);
        expect(inCard(settings, 'Multiple-Answer Multiple Choice'), findsNothing);
        expect(inCard(settings, 'Detailed'), findsNothing);

        final create = find.widgetWithText(AppButton, 'Create Study Plan');
        final back = find.widgetWithText(AppButton, 'Back');
        final createRect = tester.getRect(create);
        final backRect = tester.getRect(back);
        expect(tester.widget<AppButton>(create).onPressed, isNotNull);
        expect(inCard(settings, '4 selected sections'), findsOneWidget);
        expect(find.text('Slide 4: Orbital motion · 2 sections'), findsNothing);
        final sourceSections = inCard(settings, 'Content Details');
        await tester.ensureVisible(sourceSections);
        await tester.tap(sourceSections);
        await tester.pumpAndSettle();
        expect(
          inCard(settings, 'Hard'),
          mode == LearningMode.quiz ? findsOneWidget : findsNothing,
        );
        expect(
          inCard(settings, 'Multiple-Answer Multiple Choice'),
          mode == LearningMode.quiz ? findsOneWidget : findsNothing,
        );
        expect(
          inCard(settings, 'Detailed'),
          sameDay ? findsOneWidget : findsNothing,
        );
        expect(
          inCard(settings, 'Slide 4: Orbital motion · 2 sections'),
          findsOneWidget,
        );
        expect(
          inCard(
            settings,
            'Section 6 · A discussion of the race between orbital periods',
          ),
          findsOneWidget,
        );
        expect(inCard(settings, 'Terminology'), findsOneWidget);
        expect(find.text(topics.first), findsNothing);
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
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
