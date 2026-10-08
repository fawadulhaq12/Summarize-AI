import '../models/chapter_model.dart';
import '../models/subject_model.dart';
import '../models/topic_model.dart';

abstract class CurriculumRepository {
  Future<List<SubjectModel>> getSubjects();
  Future<SubjectModel?> getSubjectById(String id);
  Future<SubjectModel> createSubject({
    required String name,
    String description,
    int colorValue,
  });
  Future<SubjectModel> updateSubject(SubjectModel subject);
  Future<void> deleteSubject(String subjectId);

  Future<List<ChapterModel>> getChaptersForDocument(String documentId);
  Future<ChapterModel?> getChapterById(String chapterId);

  Future<List<TopicModel>> getTopicsForChapter(String chapterId);
  Future<TopicModel?> getTopicById(String topicId);
  Future<void> toggleTopicSmartRecall(String topicId, bool inSmartRecall);
}
