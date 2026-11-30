import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/features/summarizer/presentation/providers/summary_provider.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/summary_workspace_screen.dart';

Widget createSummaryWorkspaceTestWidget() {
  return ProviderScope(
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: const SummaryWorkspaceScreen(),
    ),
  );
}

void main() {
  group('SummaryWorkspaceScreen UI/UX Refinement Tests', () {
    testWidgets('Renders all primary sections in the new information flow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createSummaryWorkspaceTestWidget());
      await tester.pumpAndSettle();

      // 1. Top Section
      expect(find.text('Text Summarizer'), findsOneWidget);
      expect(
        find.text(
          'Add text or upload a document to generate a focused summary.',
        ),
        findsOneWidget,
      );

      // 2. Main Input Card
      expect(find.text('Paste or Type Content'), findsOneWidget);
      expect(find.text('Paste from clipboard'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Start typing or upload a document'), findsOneWidget);

      // 3. Upload Document Section (Below Main Input Card)
      expect(find.text('Upload Document'), findsOneWidget);
      expect(find.textContaining('PDF, PPTX, DOCX, TXT'), findsOneWidget);

      // 4. Summary Length Section
      expect(find.text('Summary Length'), findsOneWidget);
      expect(find.text('Short'), findsOneWidget);
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Detailed'), findsOneWidget);

      // 4B. Difficulty Level Section
      expect(find.text('Difficulty Level'), findsOneWidget);
      expect(find.text('Beginner'), findsOneWidget);
      expect(find.text('Intermediate'), findsOneWidget);
      expect(find.text('Advanced'), findsOneWidget);

      // 5. Focus & Concepts Extraction Section (5 items)
      expect(find.text('Focus & Concepts Extraction'), findsOneWidget);
      expect(find.text('Key Definitions').first, findsOneWidget);
      expect(find.text('Formulas & Math'), findsOneWidget);
      expect(find.text('Exam High-Yield Points'), findsOneWidget);
      expect(
        find.text('Simple Explanation (Plain English)'),
        findsOneWidget,
      );
      expect(find.text('Step-by-Step Explanation'), findsOneWidget);

      // 6. Generate Summary CTA
      expect(find.text('Generate Summary'), findsOneWidget);

      // 7. Recent Summaries Section
      expect(find.text('Recent Summaries'), findsOneWidget);
      expect(find.text('AI Synthesized'), findsOneWidget);
      expect(find.text('View All'), findsOneWidget);
    });

    testWidgets('Enforces layout ordering: Upload Document is below Main Input Card', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createSummaryWorkspaceTestWidget());
      await tester.pumpAndSettle();

      final inputCardFinder = find.text('Paste or Type Content');
      final uploadDocFinder = find.text('Upload Document');
      final generateBtnFinder = find.text('Generate Summary');

      final inputCardY = tester.getTopLeft(inputCardFinder).dy;
      final uploadDocY = tester.getTopLeft(uploadDocFinder).dy;
      final generateBtnY = tester.getTopLeft(generateBtnFinder).dy;

      // Assert that Upload Document appears strictly below Main Input Card
      expect(uploadDocY, greaterThan(inputCardY));
      // Assert that Generate Summary button appears below Upload Document
      expect(generateBtnY, greaterThan(uploadDocY));
    });

    testWidgets('Shows validation error on empty submit and clears on input', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createSummaryWorkspaceTestWidget());
      await tester.pumpAndSettle();

      // Tap Generate Summary with empty text
      final generateBtn = find.text('Generate Summary');
      await tester.tap(generateBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Add text or upload a document first.'),
        findsOneWidget,
      );

      // Enter short text (<20 characters)
      await tester.enterText(find.byType(TextField), 'Short note');
      await tester.pumpAndSettle();

      // Submit short text
      await tester.tap(generateBtn);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('at least 30 words'),
        findsOneWidget,
      );
    });

    testWidgets('Toggles Summary Length and Focus options smoothly and verifies unselected default', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      late WidgetRef capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          child: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return MaterialApp(
                theme: AppTheme.lightTheme,
                home: const SummaryWorkspaceScreen(),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 5 options are false by default
      expect(capturedRef.read(extractKeyConceptsProvider), isFalse);
      expect(capturedRef.read(extractFormulasProvider), isFalse);
      expect(capturedRef.read(extractExamPointsProvider), isFalse);
      expect(capturedRef.read(extractSimpleExplanationProvider), isFalse);
      expect(capturedRef.read(extractStepByStepExplanationProvider), isFalse);

      // Tap Detailed
      await tester.tap(find.text('Detailed'));
      await tester.pumpAndSettle();

      // Tap Key Definitions
      await tester.tap(find.text('Key Definitions').first);
      await tester.pumpAndSettle();

      // Verify Key Definitions is now true
      expect(capturedRef.read(extractKeyConceptsProvider), isTrue);
      expect(capturedRef.read(extractFormulasProvider), isFalse);
      expect(capturedRef.read(extractExamPointsProvider), isFalse);

      // Verify no crashes or errors
      expect(find.text('Detailed'), findsOneWidget);
      expect(find.text('Key Definitions').first, findsOneWidget);
    });

    testWidgets('Updates character and word counter and allows clearing text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(createSummaryWorkspaceTestWidget());
      await tester.pumpAndSettle();

      const sampleNotes =
          'Cellular respiration is the metabolic process converting biochemical energy to ATP.';
      await tester.enterText(find.byType(TextField), sampleNotes);
      await tester.pumpAndSettle();

      // 11 words
      expect(find.text('Text ready • ~11 words'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);

      // Tap Clear
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(find.text('Start typing or upload a document'), findsOneWidget);
      expect(find.text('Paste from clipboard'), findsNothing);
      expect(find.text('Paste or Type Content'), findsOneWidget);
    });
  });
}
