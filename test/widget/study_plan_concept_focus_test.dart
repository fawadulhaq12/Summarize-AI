import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

void main() {
  final provider = studyPlanSetupNotifierProvider(null);
  const longTitle =
      'Circuit analysis for parallel loads and practical interpretation of multibranch voltage measurements';
  const rawTopics = [
    'Slide 12: $longTitle · 4 — Slide 12: Circuit analysis for parallel loads',
    'Slide 12: Worked examples for different loads · 5 — Worked examples',
    'Page 8 · 6 — Page 8 Reviewing instrument accuracy and load behavior',
    'Section · 7 — Differences between series and parallel connections',
  ];
  for (final (width, scale, dark) in [
    (320.0, 2.0, false),
    (360.0, 1.7, true),
    (390.0, 1.4, false),
    (430.0, 1.0, true),
  ]) {
    for (final (mode, heading) in [
      (LearningMode.quiz, 'Quiz Settings'),
      (LearningMode.flashcards, 'Flashcard Settings'),
      (LearningMode.summary, 'Summary Settings'),
      (LearningMode.keyPoints, 'Key Point Settings'),
    ]) {
      testWidgets('$heading wraps, aligns and selects at $width px', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 780);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final date = DateTime(2031, 2, 12);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              studyClockProvider.overrideWithValue(
                () => DateTime(2031, 2, 10, 6),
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
              home: const StudyPlanSetupScreen(initialStep: 5),
            ),
          ),
        );
        final container = ProviderScope.containerOf(
          tester.element(find.byType(StudyPlanSetupScreen)),
        );
        container.read(provider.notifier)
          ..selectContentType(mode)
          ..setDocument(id: 'source', title: 'Circuit notes', topics: rawTopics)
          ..setDateRange(date, DateTime(2031, 2, 13));
        await tester.pumpAndSettle();
        expect(find.text(heading), findsOneWidget);
        if (mode == LearningMode.quiz) {
          final lock = find.widgetWithText(SwitchListTile, 'Keep selected difficulty');
          await tester.ensureVisible(lock);
          await tester.tap(lock);
          await tester.pumpAndSettle();
          expect(container.read(provider).difficultyLocked, isTrue);
          expect(container.read(provider).quizDifficulty, 'Medium');
        }
        if (mode == LearningMode.keyPoints) {
          expect(find.text('Key points per notification'), findsOneWidget);
        }
        final title = find.text(longTitle);
        final nextTitle = find.text('Worked examples for different loads');
        final reference = find.text('Slide 12 · Section 4');
        expect(find.text(rawTopics.first), findsNothing);
        expect(find.text('Slide 12 · Section 5'), findsOneWidget);
        expect(find.text('Page 8'), findsOneWidget);
        expect(find.text('Section 7'), findsOneWidget);
        expect(
          find.text('Reviewing instrument accuracy and load behavior'),
          findsOneWidget,
        );
        expect(find.text('4 of 4 selected'), findsOneWidget);
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        final titleRect = tester.getRect(title);
        final referenceRect = tester.getRect(reference);
        final tile = find
            .ancestor(of: title, matching: find.byType(InkWell))
            .first;
        final nextTile = find
            .ancestor(of: nextTitle, matching: find.byType(InkWell))
            .first;
        final tileRect = tester.getRect(tile);
        expect(tester.getSize(tile).width, tester.getSize(nextTile).width);
        expect(titleRect.left, referenceRect.left);
        expect(titleRect.right, lessThan(tileRect.right));
        expect(referenceRect.top, greaterThanOrEqualTo(titleRect.bottom));
        expect(
          tester.renderObject<RenderParagraph>(title).didExceedMaxLines,
          isFalse,
        );
        final indicator = find.descendant(
          of: tile,
          matching: find.byIcon(Icons.check_rounded),
        );
        expect(tester.getRect(indicator).top, titleRect.top);
        final continueButton = find.widgetWithText(AppButton, 'Continue');
        final footer = tester.getRect(continueButton);
        for (final action in ['Back', 'Continue']) {
          final text = find.text(action);
          expect(
            tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
            isFalse,
          );
          expect(
            tester.getRect(text).bottom,
            lessThanOrEqualTo(
              tester.getRect(find.widgetWithText(AppButton, action)).bottom,
            ),
          );
        }
        expect(tester.widget<AppButton>(continueButton).onPressed, isNotNull);
        await tester.tap(title);
        await tester.pumpAndSettle();
        expect(
          container.read(provider).selectedTopics,
          rawTopics.skip(1).toSet(),
        );
        expect(tester.getRect(title).left, titleRect.left);
        await tester.ensureVisible(find.text('Select All'));
        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear All'));
        await tester.pumpAndSettle();
        expect(find.text('0 of 4 selected'), findsOneWidget);
        expect(tester.widget<AppButton>(continueButton).onPressed, isNull);
        await tester.tap(find.text('Select All'));
        await tester.pumpAndSettle();
        expect(container.read(provider).selectedTopics, rawTopics.toSet());
        expect(tester.getRect(continueButton), footer);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
