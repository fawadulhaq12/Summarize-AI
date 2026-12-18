import 'dart:convert';
import '../../../../core/utils/record_id.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../concepts/domain/repositories/concepts_repository.dart';
import '../../../concepts/domain/models/concept_model.dart';
import '../../../smart_recall/domain/models/recall_item_model.dart';
import '../../../smart_recall/data/repositories/local_topic_recall_store.dart';
import '../../domain/models/chapter_model.dart';
import '../../domain/models/subject_model.dart';
import '../../domain/models/topic_model.dart';
import '../../domain/repositories/curriculum_repository.dart';

class SourceCurriculumRepository implements CurriculumRepository {
  SourceCurriculumRepository(this.concepts, this.storage, this.owner);
  final ConceptsRepository concepts;
  final StorageService storage;
  final String? owner;

  String get _key => 'curriculum_subjects.$owner';
  LocalTopicRecallStore get _recall => LocalTopicRecallStore(storage, owner);

  @override
  Future<List<SubjectModel>> getSubjects() async {
    if (owner == null) return [];
    final saved = storage.getString(_key);
    if (saved == null) return [];
    return (jsonDecode(saved) as List)
        .map(
          (value) => SubjectModel(
            id: value['id'] as String,
            name: value['name'] as String,
            description: value['description'] as String,
            colorValue: value['color'] as int,
            createdAt: DateTime.parse(value['created'] as String),
          ),
        )
        .toList();
  }

  Future<void> _save(List<SubjectModel> subjects) async {
    if (owner == null) throw StateError('Sign in to manage subjects.');
    if (!await storage.setString(
      _key,
      jsonEncode(
        subjects
            .map(
              (subject) => {
                'id': subject.id,
                'name': subject.name,
                'description': subject.description,
                'color': subject.colorValue,
                'created': subject.createdAt.toIso8601String(),
              },
            )
            .toList(),
      ),
    )) {
      throw StateError('Could not save subjects.');
    }
  }

  @override
  Future<SubjectModel?> getSubjectById(String id) async =>
      (await getSubjects()).where((subject) => subject.id == id).firstOrNull;

  @override
  Future<SubjectModel> createSubject({
    required String name,
    String description = '',
    int colorValue = 0xFF3B82F6,
  }) async {
    if (name.trim().isEmpty) throw StateError('Enter a subject name.');
    final subject = SubjectModel(
      id: newRecordId(),
      name: name.trim(),
      description: description.trim(),
      colorValue: colorValue,
      createdAt: DateTime.now(),
    );
    await _save([...await getSubjects(), subject]);
    return subject;
  }

  @override
  Future<SubjectModel> updateSubject(SubjectModel subject) async {
    if (subject.name.trim().isEmpty) throw StateError('Enter a subject name.');
    await _save(
      (await getSubjects())
          .map((old) => old.id == subject.id ? subject : old)
          .toList(),
    );
    return subject;
  }

  @override
  Future<void> deleteSubject(String subjectId) async => _save(
    (await getSubjects()).where((subject) => subject.id != subjectId).toList(),
  );

  String _id(String document, String concept) => '$document~$concept';
  String _document(String id) => id.split('~').first;
  Future<ConceptModel?> _concept(String id) async =>
      (await concepts.getConceptsForDocument(_document(id)))
          .where((concept) => _id(concept.documentId, concept.id) == id)
          .firstOrNull;

  @override
  Future<List<ChapterModel>> getChaptersForDocument(String documentId) async {
    final sections = await concepts.getConceptsForDocument(documentId);
    return sections.indexed.map((entry) {
      final concept = entry.$2;
      return ChapterModel(
        id: _id(documentId, concept.id),
        documentId: documentId,
        subjectId: documentId,
        chapterNumber: entry.$1 + 1,
        title: concept.title,
        pageRange: concept.category,
        topicCount: 1,
        isAiGenerated: false,
      );
    }).toList();
  }

  @override
  Future<ChapterModel?> getChapterById(String chapterId) async =>
      (await getChaptersForDocument(
        _document(chapterId),
      )).where((chapter) => chapter.id == chapterId).firstOrNull;

  @override
  Future<List<TopicModel>> getTopicsForChapter(String chapterId) async {
    final concept = await _concept(chapterId);
    if (concept == null) return [];
    return [
      TopicModel(
        id: chapterId,
        chapterId: chapterId,
        documentId: concept.documentId,
        subjectId: concept.documentId,
        title: concept.title,
        summary: concept.explanation,
        simpleExplanation: concept.explanation,
        keyConcepts: concept.explanation.split('\n\n'),
        isInSmartRecall: _recall.items().any((item) => item.id == chapterId),
      ),
    ];
  }

  @override
  Future<TopicModel?> getTopicById(String topicId) async =>
      (await getTopicsForChapter(topicId)).firstOrNull;

  @override
  Future<void> toggleTopicSmartRecall(
    String topicId,
    bool inSmartRecall,
  ) async {
    final before = _recall.items().where((item) => item.id != topicId).toList();
    if (inSmartRecall) {
      final topic = await getTopicById(topicId);
      if (topic == null) throw StateError('Source topic not found.');
      before.add(
        RecallItemModel(
          id: topic.id,
          type: RecallItemType.keyConcept,
          title: topic.title,
          body: topic.summary,
          subjectId: topic.subjectId,
          subjectName: topic.title,
          documentId: topic.documentId,
          documentTitle: topic.title,
          conceptId: topic.id,
          dueDate: DateTime.now(),
        ),
      );
    }
    await _recall.save(before);
  }
}
