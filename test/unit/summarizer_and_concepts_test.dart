import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/concepts/data/repositories/mock_concepts_repository.dart';
import 'package:summarizeai/features/concepts/domain/models/concept_model.dart';
import 'package:summarizeai/features/summarizer/data/repositories/mock_summarizer_repository.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';

void main() {
  group('Summarizer & Key Concepts Unit Tests', () {
    late MockSummarizerRepository summarizerRepo;
    late MockConceptsRepository conceptsRepo;

    setUp(() {
      summarizerRepo = MockSummarizerRepository();
      conceptsRepo = MockConceptsRepository();
    });

    test(
      '1. Summary generation creates typed SummaryModel with valid sections',
      () async {
        final summary = await summarizerRepo.generateSummary(
          documentId: 'doc-1',
          documentTitle: 'Machine Learning Foundations.pdf',
          type: SummaryType.shortSummary,
          length: SummaryLength.medium,
        );

        expect(summary.documentId, 'doc-1');
        expect(summary.documentTitle, 'Machine Learning Foundations.pdf');
        expect(summary.summaryType, SummaryType.shortSummary);
        expect(summary.summaryLength, SummaryLength.medium);
        expect(summary.content.isNotEmpty, true);
        expect(summary.keyPoints.isNotEmpty, true);
        expect(summary.sourceReferences.isNotEmpty, true);
        expect(summary.isSaved, false);
      },
    );

    test(
      '2. Summary saving and toggling persists in repository cache',
      () async {
        final summary = await summarizerRepo.generateSummary(
          documentId: 'doc-1',
          documentTitle: 'Machine Learning Foundations.pdf',
          type: SummaryType.keyPoints,
          length: SummaryLength.short,
        );

        await summarizerRepo.toggleSaveSummary(summary.id);
        final cached = await summarizerRepo.getSummaryForDocument('doc-1');
        expect(cached?.isSaved, true);

        await summarizerRepo.toggleSaveSummary(summary.id);
        final toggledBack = await summarizerRepo.getSummaryForDocument('doc-1');
        expect(toggledBack?.isSaved, false);
      },
    );

    test(
      '3. Key concepts repository returns structured concepts with page citations',
      () async {
        final concepts = await conceptsRepo.getConceptsForDocument('doc-1');
        expect(concepts.isNotEmpty, true);

        final first = concepts.first;
        expect(first.title.isNotEmpty, true);
        expect(first.explanation.isNotEmpty, true);
        expect(first.importance, ConceptImportance.high);
        expect(first.sourcePage, isNotNull);
      },
    );

    test(
      '4. Concepts can be filtered by importance level and searched',
      () async {
        final concepts = await conceptsRepo.getConceptsForDocument('doc-1');

        final highPriority = concepts
            .where((c) => c.importance == ConceptImportance.high)
            .toList();
        expect(highPriority.isNotEmpty, true);

        final searchResult = concepts
            .where((c) => c.title.toLowerCase().contains('gradient'))
            .toList();
        expect(searchResult.isNotEmpty, true);
        expect(searchResult.first.title, contains('Gradient Descent'));
      },
    );
  });
}
