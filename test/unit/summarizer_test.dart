import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/summarizer/data/repositories/mock_summarizer_repository.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_source.dart';

void main() {
  group('SummaryModel & DefinitionItem Tests', () {
    test('DefinitionItem serializes and deserializes correctly', () {
      final item = const DefinitionItem(
        term: 'Gradient Descent',
        definition: 'An optimization algorithm that minimizes loss.',
      );

      final json = item.toJson();
      expect(json['term'], 'Gradient Descent');
      expect(json['definition'], 'An optimization algorithm that minimizes loss.');

      final parsed = DefinitionItem.fromJson(json);
      expect(parsed.term, 'Gradient Descent');
      expect(parsed.definition, 'An optimization algorithm that minimizes loss.');
    });

    test('SummaryModel.fromJson parses backend structured response', () {
      final backendJson = {
        'id': 'sum-12345',
        'document_id': 'doc-999',
        'title': 'Operating Systems Notes',
        'source_type': 'document',
        'length_mode': 'short',
        'overview': 'Operating systems manage hardware and execute user applications.',
        'key_points': [
          'Processes represent running programs.',
          'Virtual memory provides isolated address spaces.',
        ],
        'definitions': [
          {
            'term': 'Deadlock',
            'definition': 'A state where processes wait indefinitely for locks held by each other.',
          }
        ],
        'word_count': 120,
        'created_at': '2026-11-27T12:00:00Z',
        'is_saved': true,
      };

      final model = SummaryModel.fromJson(backendJson);
      expect(model.id, 'sum-12345');
      expect(model.documentId, 'doc-999');
      expect(model.documentTitle, 'Operating Systems Notes');
      expect(model.summaryLength, SummaryLength.short);
      expect(model.content, contains('Operating systems manage'));
      expect(model.keyPoints.length, 2);
      expect(model.definitions.length, 1);
      expect(model.definitions.first.term, 'Deadlock');
      expect(model.isSaved, isTrue);
    });

    test('SummaryModel.fromJson parses lengthy and medium modes', () {
      final lengthyJson = {
        'id': 'sum-long',
        'title': 'Deep Learning',
        'length_mode': 'lengthy',
        'overview': 'Deep learning utilizes artificial neural networks...',
        'key_points': [],
        'definitions': [],
      };
      final lengthyModel = SummaryModel.fromJson(lengthyJson);
      expect(lengthyModel.summaryLength, SummaryLength.long);

      final mediumJson = {
        'id': 'sum-med',
        'title': 'Data Structures',
        'length_mode': 'medium',
        'overview': 'Structures organize data...',
        'key_points': [],
        'definitions': [],
      };
      final mediumModel = SummaryModel.fromJson(mediumJson);
      expect(mediumModel.summaryLength, SummaryLength.medium);
    });
  });

  group('MockSummarizerRepository Tests', () {
    late MockSummarizerRepository repo;

    setUp(() {
      repo = MockSummarizerRepository();
    });

    test('Loads seeded initial recent summaries', () async {
      final recent = await repo.getRecentSummaries();
      expect(recent.length, greaterThanOrEqualTo(2));
      expect(recent.first.documentTitle, isNotEmpty);
    });

    test('generateSummary creates and caches new summary', () async {
      final created = await repo.generateSummary(
        documentId: 'doc-unit-1',
        documentTitle: 'Cell Biology',
        type: SummaryType.detailedSummary,
        length: SummaryLength.medium,
        sourceType: SummarySourceType.document,
        rawText: 'Mitochondria generate ATP through oxidative phosphorylation across the inner membrane. '
            'The citric acid cycle operates in the mitochondrial matrix to produce electron carriers.',
      );

      expect(created.documentId, 'doc-unit-1');
      expect(created.documentTitle, 'Cell Biology');
      expect(created.content, isNotEmpty);
      expect(created.keyPoints, isNotEmpty);

      final fetched = await repo.getSummaryForDocument('doc-unit-1');
      expect(fetched, isNotNull);
      expect(fetched?.id, created.id);
    });

    test('toggleSaveSummary toggles isSaved flag correctly', () async {
      final initial = await repo.getRecentSummaries();
      final target = initial.first;
      final wasSaved = target.isSaved;

      await repo.toggleSaveSummary(target.id);
      final updatedList = await repo.getRecentSummaries();
      final updated = updatedList.firstWhere((s) => s.id == target.id);
      expect(updated.isSaved, !wasSaved);
    });

    test('deleteSummary removes item from list', () async {
      final initial = await repo.getRecentSummaries();
      final targetId = initial.first.id;

      await repo.deleteSummary(targetId);
      final afterDelete = await repo.getRecentSummaries();
      expect(afterDelete.any((s) => s.id == targetId), isFalse);
    });
  });
}
