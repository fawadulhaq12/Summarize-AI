import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/mock_curriculum_repository.dart';
import '../../domain/models/chapter_model.dart';
import '../../domain/models/subject_model.dart';
import '../../domain/models/topic_model.dart';
import '../../domain/repositories/curriculum_repository.dart';

final curriculumRepositoryProvider = Provider<CurriculumRepository>((ref) {
  return MockCurriculumRepository();
});

class SubjectsNotifier extends StateNotifier<AsyncValue<List<SubjectModel>>> {
  final CurriculumRepository _repository;

  SubjectsNotifier(this._repository) : super(const AsyncValue.loading()) {
    loadSubjects();
  }

  Future<void> loadSubjects() async {
    state = const AsyncValue.loading();
    try {
      final subjects = await _repository.getSubjects();
      state = AsyncValue.data(subjects);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<SubjectModel> createSubject({
    required String name,
    String description = '',
    int colorValue = 0xFF3B82F6,
  }) async {
    final created = await _repository.createSubject(
      name: name,
      description: description,
      colorValue: colorValue,
    );
    await loadSubjects();
    return created;
  }

  Future<void> updateSubject(SubjectModel subject) async {
    await _repository.updateSubject(subject);
    await loadSubjects();
  }

  Future<void> deleteSubject(String subjectId) async {
    await _repository.deleteSubject(subjectId);
    await loadSubjects();
  }
}

final subjectsNotifierProvider =
    StateNotifierProvider<SubjectsNotifier, AsyncValue<List<SubjectModel>>>((
      ref,
    ) {
      final repo = ref.watch(curriculumRepositoryProvider);
      return SubjectsNotifier(repo);
    });

final subjectSearchQueryProvider = StateProvider<String>((ref) => '');

final filteredSubjectsProvider = Provider<AsyncValue<List<SubjectModel>>>((
  ref,
) {
  final query = ref.watch(subjectSearchQueryProvider).trim().toLowerCase();
  final subjectsAsync = ref.watch(subjectsNotifierProvider);

  return subjectsAsync.whenData((subjects) {
    if (query.isEmpty) return subjects;
    return subjects
        .where(
          (s) =>
              s.name.toLowerCase().contains(query) ||
              s.description.toLowerCase().contains(query),
        )
        .toList();
  });
});

final chaptersForDocumentProvider =
    FutureProvider.family<List<ChapterModel>, String>((ref, documentId) async {
      final repo = ref.watch(curriculumRepositoryProvider);
      return repo.getChaptersForDocument(documentId);
    });

final topicsForChapterProvider =
    FutureProvider.family<List<TopicModel>, String>((ref, chapterId) async {
      final repo = ref.watch(curriculumRepositoryProvider);
      return repo.getTopicsForChapter(chapterId);
    });

final currentChapterProvider = FutureProvider.family<ChapterModel?, String>((
  ref,
  chapterId,
) async {
  final repo = ref.watch(curriculumRepositoryProvider);
  return repo.getChapterById(chapterId);
});

class TopicSmartRecallNotifier extends StateNotifier<Map<String, bool>> {
  final CurriculumRepository _repository;

  TopicSmartRecallNotifier(this._repository) : super({});

  Future<void> toggleRecall(String topicId, bool currentStatus) async {
    final newStatus = !currentStatus;
    state = {...state, topicId: newStatus};
    await _repository.toggleTopicSmartRecall(topicId, newStatus);
  }
}

final topicSmartRecallNotifierProvider =
    StateNotifierProvider<TopicSmartRecallNotifier, Map<String, bool>>((ref) {
      final repo = ref.watch(curriculumRepositoryProvider);
      return TopicSmartRecallNotifier(repo);
    });
