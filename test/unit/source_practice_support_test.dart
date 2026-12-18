import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/action_items/data/repositories/source_action_items_repository.dart';
import 'package:summarizeai/features/concepts/domain/models/concept_model.dart';
import 'package:summarizeai/features/concepts/domain/repositories/concepts_repository.dart';
import 'package:summarizeai/features/curriculum/data/repositories/source_curriculum_repository.dart';
import 'package:summarizeai/features/smart_recall/data/repositories/local_topic_recall_store.dart';

class _DocumentConcepts implements ConceptsRepository {
  @override
  Future<List<ConceptModel>> getConceptsForDocument(String documentId) async =>
      [
        ConceptModel(
          id: 'section-1',
          documentId: documentId,
          title: 'Current',
          explanation: 'Electric current is the rate of charge flow.',
          importance: ConceptImportance.high,
          sourcePage: 1,
        ),
        ConceptModel(
          id: 'section-2',
          documentId: documentId,
          title: 'Resistance',
          explanation: 'V = I × R relates voltage, current and resistance.',
          importance: ConceptImportance.high,
          sourcePage: 2,
        ),
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late StorageService storage;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.init();
  });

  test(
    'Action drafts derive only actual instructions and persist per owner',
    () async {
      final first = SourceActionItemsRepository(storage, 'owner-a');
      expect(await first.getPendingActionItems(), isEmpty);
      final items = await first.extractActionItems(
        summaryId: 'summary-a',
        content:
            'Current is the flow of charge. Review the circuit diagram before class.',
      );
      expect(items, hasLength(1));
      expect(items.single.title, startsWith('Review'));
      expect(items.single.deadline, isNull);
      final reopened = SourceActionItemsRepository(storage, 'owner-a');
      expect(
        (await reopened.getPendingActionItems()).single.id,
        items.single.id,
      );
      await reopened.markConverted([items.single.id]);
      expect(await reopened.getPendingActionItems(), isEmpty);
      expect(
        await SourceActionItemsRepository(
          storage,
          'owner-b',
        ).getPendingActionItems(),
        isEmpty,
      );
    },
  );

  test(
    'Curriculum uses actual document sections and persists selected topics',
    () async {
      final repo = SourceCurriculumRepository(
        _DocumentConcepts(),
        storage,
        'owner-a',
      );
      expect(await repo.getSubjects(), isEmpty);
      final subject = await repo.createSubject(name: 'Circuits');
      final reopened = SourceCurriculumRepository(
        _DocumentConcepts(),
        storage,
        'owner-a',
      );
      expect((await reopened.getSubjectById(subject.id))?.name, 'Circuits');
      final chapters = await reopened.getChaptersForDocument('document-a');
      expect(chapters.map((chapter) => chapter.title), [
        'Current',
        'Resistance',
      ]);
      final topic = (await reopened.getTopicsForChapter(
        chapters.last.id,
      )).single;
      expect(topic.summary, contains('V = I × R'));
      await reopened.toggleTopicSmartRecall(topic.id, true);
      expect(
        LocalTopicRecallStore(storage, 'owner-a').items().single.id,
        topic.id,
      );
      expect(LocalTopicRecallStore(storage, 'owner-b').items(), isEmpty);
      await reopened.toggleTopicSmartRecall(topic.id, false);
      expect(LocalTopicRecallStore(storage, 'owner-a').items(), isEmpty);
    },
  );
}
