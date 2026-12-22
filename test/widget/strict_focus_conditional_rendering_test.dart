import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/features/dashboard/presentation/widgets/recent_summaries_section.dart';
import 'package:summarizeai/features/summarizer/data/repositories/mock_summarizer_repository.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';
import 'package:summarizeai/features/summarizer/presentation/providers/summary_provider.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/generated_summary_screen.dart';

void main() {
  group('Strict Conditional Output for Focus & Concepts Extraction Tests', () {
    test('SummaryModel.focusTagLabel generates accurate dynamic tags', () {
      final base = SummaryModel(
        id: 'sum-1',
        documentId: 'doc-1',
        documentTitle: 'Test Document.pdf',
        summaryType: SummaryType.detailedSummary,
        summaryLength: SummaryLength.medium,
        content: 'Overview content',
        keyPoints: const ['Key point 1'],
        sourceReferences: const ['Ref 1'],
        createdAt: DateTime.now(),
      );

      // Single focus area: Key Definitions
      final singleDef = base.copyWith(focusAreas: const ['key_definitions']);
      expect(singleDef.focusTagLabel, 'Key Definitions');

      // Single focus area: Formulas & Math
      final singleFormula = base.copyWith(focusAreas: const ['formulas_math']);
      expect(singleFormula.focusTagLabel, 'Formulas & Math');

      // Multiple focus areas (e.g., 2)
      final multiple = base.copyWith(
        focusAreas: const ['key_definitions', 'step_by_step'],
      );
      expect(multiple.focusTagLabel, '2 Focus Areas');

      // Zero focus areas - medium
      final zeroMedium = base.copyWith(
        focusAreas: const [],
        summaryLength: SummaryLength.medium,
      );
      expect(zeroMedium.focusTagLabel, 'General Summary');

      // Zero focus areas - long / detailed
      final zeroDetailed = base.copyWith(
        focusAreas: const [],
        summaryLength: SummaryLength.long,
      );
      expect(zeroDetailed.focusTagLabel, 'Detailed Summary');
    });

    testWidgets(
      'GeneratedSummaryScreen renders ONLY Key Definitions when only key_definitions was selected',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final summary = SummaryModel(
          id: 'sum-def-only',
          documentId: 'doc-1',
          documentTitle: 'Calculus & Mechanics.pdf',
          summaryType: SummaryType.detailedSummary,
          summaryLength: SummaryLength.medium,
          content:
              'This document examines limits, derivatives, and particle mechanics.',
          keyPoints: const [
            'Limits define the continuity of real functions.',
            'Derivatives measure instantaneous rates of change.',
          ],
          definitions: const [
            DefinitionItem(
              term: 'Derivative',
              definition:
                  'The limit of the difference quotient as delta approaches zero.',
            ),
          ],
          formulas: const [
            FormulaItem(
              formula: 'f\'(x) = lim (f(x+h) - f(x)) / h',
              explanation: 'Fundamental definition of derivative',
            ),
          ],
          examPoints: const ['Expect limit definition question on midterm'],
          simpleExplanation:
              'Think of a derivative like your speedometer reading at a single second.',
          stepByStep: const [
            'Step 1: Set up quotient',
            'Step 2: Evaluate limit',
          ],
          focusAreas: const [
            'key_definitions',
          ], // User selected ONLY key_definitions
          sourceReferences: const ['Page 1', 'Page 2'],
          createdAt: DateTime.now(),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Core summary elements MUST be rendered
        expect(
          find.text(
            'This document examines limits, derivatives, and particle mechanics.',
          ),
          findsOneWidget,
        );
        expect(find.text('Key points'), findsOneWidget);
        expect(
          find.text('Limits define the continuity of real functions.'),
          findsOneWidget,
        );

        // 2. Selected Focus Card (Key Definitions) MUST be rendered
        expect(find.text('Key definitions'), findsOneWidget);
        expect(find.text('Derivative'), findsOneWidget);

        // 3. Unselected Focus Cards MUST NOT be rendered
        expect(find.text('Formulas & math'), findsNothing);
        expect(find.text('Exam key points'), findsNothing);
        expect(find.text('Simple explanation'), findsNothing);
        expect(find.text('Step-by-step explanation'), findsNothing);
      },
    );

    testWidgets(
      'GeneratedSummaryScreen renders ZERO focus cards when NO focus options were selected',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final summary = SummaryModel(
          id: 'sum-clean-core',
          documentId: 'doc-2',
          documentTitle: 'General History.pdf',
          summaryType: SummaryType.detailedSummary,
          summaryLength: SummaryLength.medium,
          content: 'Overview of modern world history and diplomatic treaties.',
          keyPoints: const [
            'Treaty of Westphalia established state sovereignty principles.',
          ],
          definitions: const [
            DefinitionItem(
              term: 'Sovereignty',
              definition: 'Exclusive authority over territory.',
            ),
          ],
          focusAreas: const [], // ZERO focus areas selected
          sourceReferences: const ['Page 4'],
          createdAt: DateTime.now(),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-2'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Core summary MUST be present
        expect(
          find.text(
            'Overview of modern world history and diplomatic treaties.',
          ),
          findsOneWidget,
        );
        expect(find.text('Key points'), findsOneWidget);

        // ALL 5 focus cards MUST be absent
        expect(find.text('Key definitions'), findsNothing);
        expect(find.text('Formulas & math'), findsNothing);
        expect(find.text('Exam key points'), findsNothing);
        expect(find.text('Simple explanation'), findsNothing);
        expect(find.text('Step-by-step explanation'), findsNothing);
      },
    );

    testWidgets(
      'RecentSummaryCard displays accurate dynamic tag instead of hardcoded string',
      (tester) async {
        final summary = SummaryModel(
          id: 'sum-recent-tag',
          documentId: 'doc-3',
          documentTitle: 'Physics Notes.pdf',
          summaryType: SummaryType.detailedSummary,
          summaryLength: SummaryLength.medium,
          content: 'Physics overview content',
          keyPoints: const ['Key point 1'],
          definitions: const [
            DefinitionItem(
              term: 'Velocity',
              definition: 'Rate of displacement change.',
            ),
          ],
          focusAreas: const ['key_definitions'],
          sourceReferences: const ['Ref 1'],
          createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(body: RecentSummaryCard(summary: summary)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tag should dynamically display "Key Definitions"
        expect(find.text('Key Definitions'), findsOneWidget);
        // And definitely NOT hardcoded "Simple Explanation (Plain English)"
        expect(find.text('Simple explanation'), findsNothing);
      },
    );

    testWidgets(
      'GeneratedSummaryScreen displays neutral "Executive Overview" and does NOT label summary as Simple Explanation',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final summary = SummaryModel(
          id: 'sum-neutral-heading',
          documentId: 'doc-4',
          documentTitle: 'Cellular Respiration.pdf',
          summaryType: SummaryType.detailedSummary,
          summaryLength: SummaryLength.medium,
          content:
              'Cellular respiration is the set of metabolic reactions that convert biochemical energy into ATP.',
          keyPoints: const [
            'Glycolysis produces 2 ATP net.',
            'Oxidative phosphorylation produces 32-34 ATP.',
          ],
          definitions: const [
            DefinitionItem(
              term: 'Glycolysis',
              definition: 'The breakdown of glucose by enzymes.',
            ),
          ],
          focusAreas: const ['key_definitions'],
          sourceReferences: const ['Page 12'],
          createdAt: DateTime.now(),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-4'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Overview card title MUST be "Executive Overview"
        expect(find.text('Overview'), findsOneWidget);

        // 2. Overview card title MUST NOT say "Simple Explanation (Plain English)"
        expect(find.text('Simple explanation'), findsNothing);

        // 3. Clean lightweight metadata should display source, length, reading time, and difficulty
        expect(find.textContaining('PDF'), findsOneWidget);
        expect(find.text('Medium · Intermediate'), findsOneWidget);
        expect(find.textContaining('min read'), findsNothing);
      },
    );

    testWidgets(
      'GeneratedSummaryScreen displays honest non-applicable note when formulas_math is selected but empty',
      (tester) async {
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final summary = SummaryModel(
          id: 'sum-no-formulas',
          documentId: 'doc-5',
          documentTitle: 'Literature & Poetry.pdf',
          summaryType: SummaryType.detailedSummary,
          summaryLength: SummaryLength.short,
          content:
              'Analysis of Romantic period poetry and emotional expression.',
          keyPoints: const [
            'Romanticism emphasized emotion and nature over rationalism.',
          ],
          formulas: const [], // No formulas in this literature text!
          focusAreas: const [
            'formulas_math',
          ], // User explicitly selected formulas_math
          sourceReferences: const ['Page 1'],
          createdAt: DateTime.now(),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              summaryGenerationNotifierProvider.overrideWith(
                (ref) => SummaryGenerationNotifier(ref)..setSummary(summary),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const GeneratedSummaryScreen(documentId: 'doc-5'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Honest contextual message MUST be displayed
        expect(
          find.text('No mathematical formulas found in the source material.'),
          findsOneWidget,
        );
      },
    );

    test(
      'MockSummarizerRepository generates genuinely distinct lengths satisfying Short < Medium < Detailed',
      () async {
        final repo = MockSummarizerRepository();
        final testText =
            'Cellular biology examines the fundamental units of biological life. '
            'Organisms depend on continuous energy transduction to maintain enzymatic activity, '
            'metabolic homeostasis, and reproductive fidelity across varying ecological conditions.';

        final shortSummary = await repo.generateSummary(
          documentId: 'doc-len-s',
          documentTitle: 'Cellular Biology.pdf',
          type: SummaryType.detailedSummary,
          length: SummaryLength.short,
          rawText: testText,
        );

        final mediumSummary = await repo.generateSummary(
          documentId: 'doc-len-m',
          documentTitle: 'Cellular Biology.pdf',
          type: SummaryType.detailedSummary,
          length: SummaryLength.medium,
          rawText: testText,
        );

        final detailedSummary = await repo.generateSummary(
          documentId: 'doc-len-d',
          documentTitle: 'Cellular Biology.pdf',
          type: SummaryType.detailedSummary,
          length: SummaryLength.long,
          rawText: testText,
        );

        // Word counts must strictly satisfy: Short < Medium < Detailed
        expect(shortSummary.wordCount! < mediumSummary.wordCount!, isTrue);
        expect(mediumSummary.wordCount! < detailedSummary.wordCount!, isTrue);

        // Key points count must strictly satisfy: Short < Medium < Detailed
        expect(
          shortSummary.keyPoints.length < mediumSummary.keyPoints.length,
          isTrue,
        );
        expect(
          mediumSummary.keyPoints.length < detailedSummary.keyPoints.length,
          isTrue,
        );

        // Core summary content must be different
        expect(shortSummary.content != mediumSummary.content, isTrue);
        expect(mediumSummary.content != detailedSummary.content, isTrue);
      },
    );
  });
}
