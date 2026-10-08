import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/action_items/data/repositories/mock_action_items_repository.dart';
import 'package:summarizeai/features/action_items/domain/models/action_item_model.dart';
import 'package:summarizeai/features/documents/domain/models/document_model.dart';
import 'package:summarizeai/features/profile/domain/models/user_experience_mode.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_model.dart';
import 'package:summarizeai/features/summarizer/domain/models/summary_source.dart';

void main() {
  group('Phase 3: SummarySource & Experience Mode Tests', () {
    test(
      'SummarySource.fromPastedText calculates word & character counts correctly',
      () {
        const sampleText =
            'This is a test paragraph designed to verify word count calculation.';
        final source = SummarySource.fromPastedText(
          id: 'text-test-1',
          text: sampleText,
        );

        expect(source.type, SummarySourceType.pastedText);
        expect(source.characterCount, sampleText.length);
        expect(source.wordCount, 11);
        expect(source.isDocument, isFalse);
        expect(source.isPastedText, isTrue);
        expect(source.pageCount, isNull);
        expect(source.documentType, isNull);
        expect(source.title, isNotEmpty);
      },
    );

    test(
      'SummarySource.fromDocument retains original document attributes truthfully',
      () {
        final doc = DocumentModel(
          id: 'doc-101',
          title: 'Q3 Financial Report.pdf',
          type: DocumentType.pdf,
          sizeBytes: 1024 * 1024 * 2,
          createdAt: DateTime(2025, 3, 1),
          pageCount: 15,
          status: DocumentStatus.ready,
        );

        final source = SummarySource.fromDocument(doc);

        expect(source.type, SummarySourceType.document);
        expect(source.isDocument, isTrue);
        expect(source.isPastedText, isFalse);
        expect(source.id, 'doc-101');
        expect(source.title, 'Q3 Financial Report.pdf');
        expect(source.pageCount, 15);
        expect(source.documentType, DocumentType.pdf);
      },
    );

    test(
      'UserExperienceMode enum exposes correct labels, icons, and descriptions',
      () {
        expect(UserExperienceMode.study.title, 'Study Mode');
        expect(UserExperienceMode.study.subtitle, contains('revision'));
        expect(UserExperienceMode.study.isStudy, isTrue);
        expect(UserExperienceMode.study.isWork, isFalse);

        expect(UserExperienceMode.work.title, 'Work Mode');
        expect(
          UserExperienceMode.work.subtitle.toLowerCase(),
          contains('action items'),
        );
        expect(UserExperienceMode.work.isWork, isTrue);
        expect(UserExperienceMode.work.isStudy, isFalse);
      },
    );
  });

  group('Phase 3: Action Items Extraction & Repository Tests', () {
    late MockActionItemsRepository repository;

    setUp(() {
      repository = MockActionItemsRepository();
    });

    test(
      'MockActionItemsRepository extracts proposed items from summary text',
      () async {
        final summary = SummaryModel(
          id: 'sum-1',
          documentId: 'doc-work',
          documentTitle: 'Executive Staff Meeting',
          summaryType: SummaryType.keyPoints,
          summaryLength: SummaryLength.medium,
          content:
              'Review deployment metrics. Update AWS credentials before Friday.',
          keyPoints: const [
            'Deployment metrics need review',
            'AWS credentials expiring',
          ],
          sourceReferences: const ['Section 1', 'Section 2'],
          createdAt: DateTime.now(),
          sourceType: SummarySourceType.document,
        );

        final items = await repository.extractActionItems(
          summaryId: summary.id,
          content: summary.content,
          documentTitle: summary.documentTitle,
        );

        expect(items, isNotEmpty);
        for (final item in items) {
          expect(item.status, ActionItemStatus.proposed);
          expect(item.title, isNotEmpty);
          expect(item.priority, isNotNull);
          expect(item.summaryId, summary.id);
        }
      },
    );

    test(
      'ActionItem copyWith updates status, priority, and titles accurately',
      () {
        const original = ActionItem(
          id: 'act-1',
          summaryId: 's-1',
          title: 'Original Title',
          description: 'Original Description',
          priority: ActionItemPriority.medium,
          status: ActionItemStatus.proposed,
          sourceReference: ActionItemSourceReference(
            section: 'Sprint Goals',
            excerpt: 'Sample reference text',
          ),
        );

        final approved = original.copyWith(
          title: 'Updated Title',
          priority: ActionItemPriority.high,
          status: ActionItemStatus.approved,
        );

        expect(approved.id, original.id);
        expect(approved.title, 'Updated Title');
        expect(approved.priority, ActionItemPriority.high);
        expect(approved.status, ActionItemStatus.approved);
        expect(approved.sourceReference?.section, 'Sprint Goals');
      },
    );

    test('ActionItemsRepository manages updates and conversion', () async {
      final items = await repository.extractActionItems(
        summaryId: 'sum-2',
        content: 'Audit security vulnerabilities. Ship version 3.0 update.',
        documentTitle: 'Sprint Retrospective',
      );

      final firstItem = items.first;
      await repository.updateActionItem(
        firstItem.copyWith(status: ActionItemStatus.approved),
      );

      var pending = await repository.getPendingActionItems();
      expect(
        pending.firstWhere((i) => i.id == firstItem.id).status,
        ActionItemStatus.approved,
      );

      await repository.markConverted([firstItem.id]);
      pending = await repository.getPendingActionItems();
      expect(pending.any((i) => i.id == firstItem.id), isFalse);
    });
  });
}
