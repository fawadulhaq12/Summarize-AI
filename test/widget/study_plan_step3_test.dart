import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/features/documents/data/repositories/mock_documents_repository.dart';
import 'package:summarizeai/features/documents/presentation/providers/documents_provider.dart';
import 'package:summarizeai/features/study_plan/data/repositories/mock_study_plan_repository.dart';
import 'package:summarizeai/features/study_plan/presentation/providers/study_plan_provider.dart';
import 'package:summarizeai/features/study_plan/presentation/screens/study_plan_setup_screen.dart';

Widget wrapWithProviders(Widget child) {
  return ProviderScope(
    overrides: [
      documentsRepositoryProvider.overrideWithValue(MockDocumentsRepository()),
      studyPlanRepositoryProvider.overrideWithValue(MockStudyPlanRepository()),
    ],
    child: MaterialApp(theme: AppTheme.lightTheme, home: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
      expect(find.textContaining('pages'), findsWidgets);

      // Recommendation Card
      expect(find.text('Recommended Study Period'), findsOneWidget);
      // Since recommendation is applied by default, button shows 'Applied'
      expect(find.text('Applied'), findsOneWidget);

      // Quick Duration Presets
      expect(find.textContaining('1 Day'), findsOneWidget);
      expect(find.textContaining('1 Week'), findsOneWidget);
      expect(find.textContaining('2 Weeks'), findsOneWidget);
      expect(find.textContaining('1 Month'), findsOneWidget);
      expect(find.text('Custom'), findsOneWidget);

      // Range summary below calendar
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

    testWidgets('Full flow to Step 5 shows Maximum notifications per day and Step 7 shows Study Period', (tester) async {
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
      // Step 3 -> 4
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 4 of 7'), findsOneWidget);

      // Step 4 -> 5
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 5 of 7'), findsOneWidget);
      expect(find.text('Maximum notifications per day'), findsOneWidget);
      expect(find.textContaining('notifications/day ×'), findsOneWidget);

      // Step 5 -> 6
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 6 of 7'), findsOneWidget);

      // Step 6 -> 7
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 7 of 7'), findsOneWidget);
      expect(find.text('Schedule Preview'), findsOneWidget);
      expect(find.text('Study Period'), findsOneWidget);
      expect(find.text('Duration'), findsOneWidget);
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

