import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/concepts/presentation/screens/key_concepts_screen.dart';
import 'package:summarizeai/features/documents/data/repositories/mock_documents_repository.dart';
import 'package:summarizeai/features/documents/domain/models/document_model.dart';
import 'package:summarizeai/features/documents/presentation/providers/documents_provider.dart';
import 'package:summarizeai/features/documents/presentation/screens/document_details_screen.dart';
import 'package:summarizeai/features/documents/presentation/screens/document_preview_screen.dart';
import 'package:summarizeai/features/documents/presentation/screens/document_processing_screen.dart';
import 'package:summarizeai/features/documents/presentation/screens/documents_screen.dart';
import 'package:summarizeai/features/documents/presentation/screens/upload_document_screen.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';
import 'package:summarizeai/features/summarizer/presentation/providers/summary_provider.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/generated_summary_screen.dart';
import 'package:summarizeai/features/summarizer/presentation/screens/summary_options_screen.dart';
import 'package:summarizeai/features/concepts/data/repositories/mock_concepts_repository.dart';
import 'package:summarizeai/features/concepts/presentation/providers/concepts_provider.dart';

class TestDocumentsRepository extends MockDocumentsRepository {
  @override
  Future<List<DocumentModel>> getDocuments() async {
    return [
      DocumentModel(
        id: 'doc-1',
        title: 'Machine Learning Foundations.pdf',
        type: DocumentType.pdf,
        sizeBytes: 2450000,
        createdAt: DateTime.now(),
        pageCount: 12,
        status: DocumentStatus.ready,
      ),
    ];
  }

  @override
  Future<DocumentModel?> getDocumentById(String id) async {
    return DocumentModel(
      id: id,
      title: 'Machine Learning Foundations.pdf',
      type: DocumentType.pdf,
      sizeBytes: 2450000,
      createdAt: DateTime.now(),
      pageCount: 12,
      status: DocumentStatus.ready,
    );
  }

  @override
  Stream<DocumentStatus> processDocumentStream(String id) {
    return Stream.value(DocumentStatus.uploading);
  }
}

Widget createTestApp(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: [
      documentsRepositoryProvider.overrideWithValue(TestDocumentsRepository()),
      conceptsRepositoryProvider.overrideWithValue(MockConceptsRepository()),
      ...overrides,
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Screens 9-16 Widget Tests', () {
    testWidgets(
      'Screen 9: Document Library renders academic content filters without an upload FAB',
      (tester) async {
        await tester.pumpWidget(createTestApp(const DocumentsScreen()));
        await tester.pumpAndSettle();

        expect(find.text('My Documents'), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.text('All'), findsOneWidget);
        expect(find.text('Quiz'), findsOneWidget);
        expect(find.text('Summaries'), findsOneWidget);
        expect(find.text('Flashcards'), findsOneWidget);
        expect(find.text('Upload Document'), findsNothing);
      },
    );

    testWidgets(
      'Screen 10: Upload Document renders drop area and format specifications',
      (tester) async {
        await tester.pumpWidget(createTestApp(const UploadDocumentScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Upload Document'), findsOneWidget);
        expect(find.text('Tap to Browse or Drop File'), findsOneWidget);
        expect(find.textContaining('PDF, DOCX, TXT'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Upload & Process'), findsOneWidget);
      },
    );

    testWidgets(
      'Screen 11: Document Processing renders stages and progress bar',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(const DocumentProcessingScreen(documentId: 'doc-1')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('Document Processing'), findsOneWidget);
        expect(find.text('Pipeline Stages'), findsOneWidget);
        expect(find.text('Uploading Document'), findsOneWidget);
        expect(find.text('Extracting Content & Text'), findsOneWidget);
        expect(find.text('AI Indexing & Analysis'), findsOneWidget);
        expect(find.text('Ready for Study & Recall'), findsOneWidget);
      },
    );

    testWidgets('Screen 12: Document Details renders specs and action cards', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestApp(const DocumentDetailsScreen(documentId: 'doc-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Document Details'), findsOneWidget);
      expect(find.text('Metadata & Specifications'), findsOneWidget);
      expect(find.text('AI & Study Actions'), findsOneWidget);
      expect(find.text('View Document'), findsOneWidget);
      expect(find.text('Generate Summary'), findsOneWidget);
      expect(find.text('Extract Key Concepts'), findsOneWidget);
      expect(find.text('Generate MCQs'), findsOneWidget);
      expect(find.text('Generate Flashcards'), findsOneWidget);
    });

    testWidgets(
      'Screen 13: Document Preview renders reader canvas and zoom controls',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(const DocumentPreviewScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();

        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.byIcon(Icons.zoom_in_rounded), findsOneWidget);
        expect(find.byIcon(Icons.zoom_out_rounded), findsOneWidget);
        expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);
        expect(find.textContaining('Page 1 of'), findsWidgets);
      },
    );

    testWidgets(
      'Screen 14: Summary Options delegates to unified Text Summarizer screen',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(const SummaryOptionsScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Text Summarizer'), findsOneWidget);
        expect(find.text('Paste or Type Content'), findsOneWidget);
        expect(find.text('Upload Document'), findsOneWidget);
        expect(find.text('Summary Length'), findsOneWidget);
        expect(find.text('Short'), findsOneWidget);
        expect(find.text('Medium'), findsOneWidget);
        expect(find.text('Detailed'), findsOneWidget);
        expect(find.text('Focus & Concepts Extraction'), findsOneWidget);
        expect(find.text('Key Definitions').first, findsOneWidget);
        expect(find.text('Formulas & Math'), findsOneWidget);
        expect(find.text('Exam High-Yield Points'), findsOneWidget);
        expect(find.text('Generate Summary'), findsOneWidget);

        // Verify retired duplicate screen sections & clutter
        expect(find.text('Summary Configuration'), findsNothing);
        expect(find.text('Target Scope'), findsNothing);
        expect(find.text('1. Target Scope'), findsNothing);
        expect(find.text('NOTIFICATION READY'), findsNothing);
        expect(find.textContaining('~150 words'), findsNothing);
        expect(find.textContaining('~350 words'), findsNothing);
        expect(find.textContaining('~700 words'), findsNothing);
        expect(find.text('Auto-Schedule Notification Flashcards'), findsNothing);
      },
    );

    testWidgets(
      'Screen 15: Generated Summary renders content, takeaways, and references',
      (tester) async {
        final mockSummary = SummaryModel(
          id: 'sum-test-1',
          documentId: 'doc-1',
          documentTitle: 'Machine Learning Foundations.pdf',
          summaryType: SummaryType.shortSummary,
          summaryLength: SummaryLength.medium,
          content:
              'This is a test summary content for statistical learning and neural networks.',
          keyPoints: ['Core takeaway point 1', 'Core takeaway point 2'],
          sourceReferences: ['Section 1.1, Page 2', 'Section 2.1, Page 6'],
          createdAt: DateTime.now(),
        );

        await tester.pumpWidget(
          createTestApp(
            const GeneratedSummaryScreen(documentId: 'doc-1'),
            overrides: [
              summaryGenerationNotifierProvider.overrideWith((ref) {
                final notifier = SummaryGenerationNotifier(ref);
                notifier.state = SummaryGenerationState(
                  isLoading: false,
                  summary: mockSummary,
                );
                return notifier;
              }),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Generated Summary'), findsOneWidget);
        expect(find.text('Executive Overview'), findsOneWidget);
        expect(find.textContaining('statistical learning'), findsOneWidget);
        expect(find.text('Core Takeaways & Findings'), findsOneWidget);
        expect(find.text('Document Source References'), findsOneWidget);
        expect(find.text('Section 1.1, Page 2'), findsOneWidget);
        expect(find.text('Regenerate'), findsOneWidget);

        // Verify ONLY the 2 streamlined Suggested Next Actions cards exist
        expect(find.text('Suggested Next Actions'), findsOneWidget);
        expect(find.text('Schedule Notifications'), findsOneWidget);
        expect(find.text('Set smart study reminders directly from this document'), findsOneWidget);
        expect(find.text('Convert to Tasks'), findsOneWidget);
        expect(find.text('Turn key points into actionable daily study tasks'), findsOneWidget);

        // Verify the 5 removed cards are completely gone
        expect(find.text('Create Book Study Plan'), findsNothing);
        expect(find.text('Generate Practice MCQs'), findsNothing);
        expect(find.text('Create Flashcards'), findsNothing);
        expect(find.text('Add to Smart Recall'), findsNothing);
        expect(find.text('Explain with AI Assistant'), findsNothing);
      },
    );

    testWidgets(
      'Screen 16: Key Concepts renders search, chips, and accordion cards',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(const KeyConceptsScreen(documentId: 'doc-1')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Key Concepts'), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(
          find.widgetWithText(ChoiceChip, 'All Priorities'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(ChoiceChip, 'High Priority'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(ChoiceChip, 'Medium Priority'),
          findsOneWidget,
        );
        expect(find.widgetWithText(ChoiceChip, 'Foundational'), findsOneWidget);
        expect(find.text('Study Flashcards'), findsOneWidget);
        expect(find.text('Generate MCQs'), findsOneWidget);
      },
    );

    testWidgets(
      'Responsive Layout Check across Mobile, Tablet, and Desktop: No Overflows',
      (tester) async {
        final testSizes = [
          const Size(360, 640), // Mobile
          const Size(768, 1024), // Tablet
          const Size(1440, 900), // Desktop
        ];

        for (final size in testSizes) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(createTestApp(const DocumentsScreen()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(createTestApp(const UploadDocumentScreen()));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            createTestApp(const DocumentDetailsScreen(documentId: 'doc-1')),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        // Reset view size
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );
  });
}
