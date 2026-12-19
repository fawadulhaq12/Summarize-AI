import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/app/theme/app_colors.dart';
import 'package:summarizeai/features/documents/data/repositories/mock_documents_repository.dart';
import 'package:summarizeai/features/documents/presentation/providers/documents_provider.dart';
import 'package:summarizeai/features/study_plan/data/repositories/mock_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/domain/models/study_plan_model.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_schedule_clock.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

class DraftStudyPlanRepository extends MockStudyPlanRepository {
  @override
  Future<StudyPlanModel?> getStudyPlanForDocument(String documentId) async =>
      StudyPlanModel(
        id: 'draft',
        documentId: documentId,
        documentTitle: 'Machine Learning Foundations.pdf',
        wordCount: 740,
        contentType: LearningMode.quiz,
        maxNotifications: 3,
      );
}

Widget wrapWithProviders(Widget child) {
  return ProviderScope(
    overrides: [
      documentsRepositoryProvider.overrideWithValue(MockDocumentsRepository()),
      studyPlanRepositoryProvider.overrideWithValue(DraftStudyPlanRepository()),
      studyRecommendationProvider.overrideWith((ref, key) async {
        throw StateError('Recommendation is unavailable in this fixture.');
      }),
      studyClockProvider.overrideWithValue(() => DateTime(2032, 7, 2, 6)),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a new draft requires a content type before continuing', (tester) async {
    await tester.pumpWidget(wrapWithProviders(const StudyPlanSetupScreen(initialStep: 1)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 7'), findsOneWidget);
    await tester.tap(find.text('Quiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 7'), findsOneWidget);
  });

  testWidgets('switches single format, retains it on Back and resets incompatible settings', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrapWithProviders(const StudyPlanSetupScreen(documentId: 'doc-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(StudyPlanSetupScreen)));
    final provider = studyPlanSetupNotifierProvider('doc-1');
    final notifier = container.read(provider.notifier);
    notifier.setQuizDifficulty('Hard');
    notifier.setMaxNotifications(2);

    void expectOnlySelected(LearningMode selected) {
      expect(container.read(provider).contentType, selected);
      for (final mode in LearningMode.values) {
        final card = tester.widget<Semantics>(
          find.byKey(ValueKey('study-format-${mode.name}')),
        );
        final decoration = (card.child! as Container).decoration! as BoxDecoration;
        final border = decoration.border! as Border;
        final expected = mode == selected;
        expect(card.properties.selected, expected, reason: mode.label);
        expect(decoration.color, expected ? AppColors.primaryLight : AppColors.surface);
        expect(border.top.color, expected ? AppColors.primary : AppColors.border);
        expect(border.top.width, expected ? 2 : 1);
      }
    }

    for (final mode in LearningMode.values) {
      await tester.tap(find.text(mode.label));
      await tester.pumpAndSettle();
      expectOnlySelected(mode);
    }
    await tester.tap(find.text('Key Points'));
    await tester.pumpAndSettle();
    expectOnlySelected(LearningMode.keyPoints);
    expect(container.read(provider).quizDifficulty, 'Medium');
    expect(container.read(provider).maxNotifications, 2);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expectOnlySelected(LearningMode.keyPoints);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('1 Week'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Key Point Settings'), findsOneWidget);
    expect(find.text('Quiz Settings'), findsNothing);
    expect(find.text('Flashcard Settings'), findsNothing);
    expect(find.text('Summary Settings'), findsNothing);
  });

  group('Study Plan Setup - Step 3 Study Period Tests', () {
    testWidgets('Step 3 renders title, workload context, recommendation card, presets and range summary', (tester) async {
      await tester.pumpWidget(
        wrapWithProviders(const StudyPlanSetupScreen(documentId: 'doc-1')),
      );
      await tester.pumpAndSettle();

      // Step 1: Document is doc-1. Click Continue to go to Step 2
      expect(find.text('Step 1 of 7'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 2: Revision format. Tap Continue
      expect(find.text('Step 2 of 7'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 3: Study Period
      expect(find.text('Step 3 of 7'), findsOneWidget);
      expect(find.text('Choose your study period'), findsOneWidget);
      expect(
        find.text('Select how long you want to spread your revision.'),
        findsOneWidget,
      );

      // Workload context
      expect(find.textContaining('740 extracted words'), findsOneWidget);

      // Recommendation Card
      expect(find.text('Recommended Study Plan'), findsOneWidget);
      expect(find.text('Use Recommended'), findsNothing);
      expect(find.text('Applied'), findsNothing);

      // Quick Duration Presets
      expect(find.textContaining('1 Day'), findsOneWidget);
      expect(find.textContaining('1 Week'), findsOneWidget);
      expect(find.textContaining('2 Weeks'), findsOneWidget);
      expect(find.textContaining('1 Month'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);

      await tester.tap(find.textContaining('1 Week'));
      await tester.pumpAndSettle();
      expect(find.text('Study period'), findsOneWidget);

      // Can proceed to Step 4
      expect(find.text('Continue'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 4 is reached without issue
      expect(find.text('Step 4 of 7'), findsOneWidget);
      expect(find.text('When should we send notifications?'), findsOneWidget);

      // Back button works and preserves Step 3 range
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 7'), findsOneWidget);
      expect(find.text('Choose your study period'), findsOneWidget);
    });

    testWidgets('Tapping 1 Day preset changes summary to 1 day', (tester) async {
      await tester.pumpWidget(
        wrapWithProviders(const StudyPlanSetupScreen(documentId: 'doc-1')),
      );
      await tester.pumpAndSettle();

      // Navigate to Step 3
      await tester.tap(find.text('Continue')); // Step 1 -> 2
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue')); // Step 2 -> 3
      await tester.pumpAndSettle();

      expect(find.text('Step 3 of 7'), findsOneWidget);

      // Tap '1 Day' preset
      final oneDayFinder = find.textContaining('1 Day');
      expect(oneDayFinder, findsOneWidget);
      await tester.tap(oneDayFinder);
      await tester.pumpAndSettle();

      // Summary badge now shows '1 day'
      expect(find.text('1 day'), findsOneWidget);
    });

    testWidgets('Full flow shows the maximum notifications and study dates on review', (tester) async {
      await tester.pumpWidget(
        wrapWithProviders(const StudyPlanSetupScreen(documentId: 'doc-1')),
      );
      await tester.pumpAndSettle();

      // Step 1 -> 2
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      // Step 2 -> 3
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('1 Week'));
      await tester.pumpAndSettle();
      // Step 3 -> 4
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 4 of 7'), findsOneWidget);

      // Step 4 -> 5
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 5 of 7'), findsOneWidget);
      expect(find.text('Maximum notifications per day'), findsOneWidget);
      expect(find.textContaining('planned reminders'), findsOneWidget);

      // Step 5 -> 6
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 6 of 7'), findsOneWidget);

      // Step 6 -> 7
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 7 of 7'), findsOneWidget);
      expect(find.text('Review Study Plan'), findsOneWidget);
      expect(find.text('Study period'), findsOneWidget);
      expect(find.textContaining('calendar'), findsOneWidget);
    });

    testWidgets('Custom mode: tap Custom, tap start date, tap end date completes range, and switching back to 1 Week preset works', (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        wrapWithProviders(const StudyPlanSetupScreen(documentId: 'doc-1')),
      );
      await tester.pumpAndSettle();

      // Navigate Step 1 -> 2 -> 3
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 of 7'), findsOneWidget);

      // Tap 'Custom' preset button
      final customFinder = find.text('Custom');
      expect(customFinder, findsOneWidget);
      await tester.tap(customFinder);
      await tester.pumpAndSettle();

      // Tap day 15 on calendar (first tap -> start date)
      final day15Finder = find.widgetWithText(InkWell, '15').first;
      await tester.ensureVisible(day15Finder);
      await tester.tap(day15Finder);
      await tester.pumpAndSettle();

      // Helper text shows "Select an end date"
      expect(find.text('Select an end date'), findsOneWidget);
      expect(find.text('Selecting...'), findsOneWidget);

      // Continue button should be disabled because only start date is selected
      final continueButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Continue'),
      );
      expect(continueButton.onPressed, isNull);

      // Tap day 22 on calendar (second tap -> end date)
      final day22Finder = find.widgetWithText(InkWell, '22').first;
      await tester.ensureVisible(day22Finder);
      await tester.tap(day22Finder);
      await tester.pumpAndSettle();

      // End date selected: range is 15 -> 22 (8 days inclusive)
      expect(find.text('8 days'), findsOneWidget);
      expect(find.text('Select an end date'), findsNothing);

      // Continue button is now enabled
      final continueButtonEnabled = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Continue'),
      );
      expect(continueButtonEnabled.onPressed, isNotNull);

      // Switch from Custom to 1 Week preset
      final oneWeekFinder = find.textContaining('1 Week');
      expect(oneWeekFinder, findsOneWidget);
      await tester.ensureVisible(oneWeekFinder);
      await tester.tap(oneWeekFinder);
      await tester.pumpAndSettle();

      // Summary updates to 7 days
      expect(find.text('7 days'), findsOneWidget);
    });
  });
}

