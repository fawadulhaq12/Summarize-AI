import '../../domain/models/notification_preference_model.dart';
import '../../domain/models/recall_item_model.dart';
import '../../domain/repositories/smart_recall_repository.dart';
import '../../domain/services/adaptive_spaced_repetition_scheduler.dart';

class MockSmartRecallRepository implements SmartRecallRepository {
  final AdaptiveSpacedRepetitionScheduler _scheduler;
  NotificationPreferenceModel _preferences;
  final List<RecallItemModel> _items;

  MockSmartRecallRepository({
    AdaptiveSpacedRepetitionScheduler scheduler =
        const AdaptiveSpacedRepetitionScheduler(),
    NotificationPreferenceModel? initialPreferences,
  }) : _scheduler = scheduler,
       _preferences = initialPreferences ?? const NotificationPreferenceModel(),
       _items = [
         // 1. Key Concept
         RecallItemModel(
           id: 'recall-1',
           type: RecallItemType.keyConcept,
           title: 'Bioavailability Definition',
           body:
               'Bioavailability is the fraction of an administered drug dose that reaches the systemic circulation in unchanged form.',
           subjectId: 'subj-pharma',
           subjectName: 'Pharmacology',
           documentId: 'doc-1',
           documentTitle: 'Principles of Clinical Pharmacology.pdf',
           chapterId: 'chap-1',
           topicId: 'topic-1',
           conceptId: 'concept-1',
           dueDate: DateTime.now().subtract(const Duration(hours: 2)),
           difficulty: 'Medium',
           intervalDays: 1,
           repetitions: 1,
           easeFactor: 2.5,
         ),

         // 2. MCQ Challenge
         RecallItemModel(
           id: 'recall-2',
           type: RecallItemType.mcqChallenge,
           title: 'First-Pass Metabolism Challenge',
           body:
               'Which route of administration completely avoids first-pass hepatic metabolism? Tap to answer.',
           subjectId: 'subj-pharma',
           subjectName: 'Pharmacology',
           documentId: 'doc-1',
           documentTitle: 'Principles of Clinical Pharmacology.pdf',
           chapterId: 'chap-1',
           topicId: 'topic-2',
           questionId: 'q-101',
           dueDate: DateTime.now().subtract(const Duration(minutes: 30)),
           difficulty: 'Hard',
           intervalDays: 2,
           repetitions: 2,
           easeFactor: 2.3,
         ),

         // 3. Flashcard
         RecallItemModel(
           id: 'recall-3',
           type: RecallItemType.flashcard,
           title: 'Agonist vs Antagonist',
           body:
               'Front: What distinguishes a full agonist from a competitive antagonist in receptor dynamics?',
           subjectId: 'subj-pharma',
           subjectName: 'Pharmacology',
           documentId: 'doc-1',
           documentTitle: 'Principles of Clinical Pharmacology.pdf',
           chapterId: 'chap-2',
           topicId: 'topic-3',
           flashcardId: 'fc-101',
           dueDate: DateTime.now().add(const Duration(hours: 3)),
           difficulty: 'Easy',
           intervalDays: 4,
           repetitions: 3,
           easeFactor: 2.65,
         ),

         // 4. Weak Concept
         RecallItemModel(
           id: 'recall-4',
           type: RecallItemType.weakConcept,
           title: 'Gradient Vanishing Mechanics',
           body:
               'You had difficulty on recent practice: Why does sigmoid saturation cause vanishing gradients in deep networks?',
           subjectId: 'subj-ml',
           subjectName: 'Machine Learning',
           documentId: 'doc-2',
           documentTitle: 'Machine Learning Foundations.pdf',
           chapterId: 'chap-3',
           topicId: 'topic-5',
           conceptId: 'concept-12',
           dueDate: DateTime.now().subtract(const Duration(hours: 1)),
           difficulty: 'Hard',
           intervalDays: 1,
           repetitions: 0,
           easeFactor: 1.7,
         ),

         // 5. Daily Report
         RecallItemModel(
           id: 'recall-5',
           type: RecallItemType.dailyReport,
           title: 'Daily Study Milestones',
           body:
               'Great focus today! You reviewed 6 key concepts and answered 14 MCQs with 85% accuracy.',
           subjectId: 'subj-ml',
           subjectName: 'Machine Learning',
           documentId: 'doc-2',
           documentTitle: 'Machine Learning Foundations.pdf',
           dueDate: DateTime.now().add(const Duration(hours: 6)),
           difficulty: 'Easy',
           intervalDays: 1,
           repetitions: 5,
           easeFactor: 2.5,
         ),
       ];

  @override
  Future<List<RecallItemModel>> getAllItems() async {
    return List.unmodifiable(_items);
  }

  @override
  Future<List<RecallItemModel>> getDueItems({String? subjectId}) async {
    final now = DateTime.now();
    return _items.where((item) {
      if (item.isCompleted) return false;
      if (subjectId != null && item.subjectId != subjectId) return false;
      return item.dueDate.isBefore(now) ||
          (item.dueDate.year == now.year &&
              item.dueDate.month == now.month &&
              item.dueDate.day == now.day);
    }).toList();
  }

  @override
  Future<List<RecallItemModel>> getWeakConcepts() async {
    return _items
        .where(
          (item) =>
              item.type == RecallItemType.weakConcept ||
              (item.easeFactor < 2.0 && !item.isCompleted),
        )
        .toList();
  }

  @override
  Future<NotificationPreferenceModel> getPreferences() async {
    return _preferences;
  }

  @override
  Future<void> updatePreferences(
    NotificationPreferenceModel preferences,
  ) async {
    _preferences = preferences;
  }

  @override
  Future<void> togglePause(bool isPaused) async {
    _preferences = _preferences.copyWith(isPaused: isPaused);
  }

  @override
  Future<RecallItemModel> submitReview({
    required String itemId,
    required RecallRating rating,
  }) async {
    final index = _items.indexWhere((e) => e.id == itemId);
    if (index == -1) {
      throw Exception('Recall item not found: $itemId');
    }

    final current = _items[index];
    final result = _scheduler.calculateNextReview(
      currentInterval: current.intervalDays,
      repetitions: current.repetitions,
      currentEaseFactor: current.easeFactor,
      rating: rating,
    );

    final updated = current.copyWith(
      intervalDays: result.nextIntervalDays,
      repetitions: result.repetitions,
      easeFactor: result.nextEaseFactor,
      dueDate: result.nextDueDate,
      lastReviewedAt: DateTime.now(),
      isCompleted: rating != RecallRating.again,
    );

    _items[index] = updated;
    return updated;
  }

  @override
  Future<void> addItems(List<RecallItemModel> items) async {
    _items.addAll(items);
  }
}
