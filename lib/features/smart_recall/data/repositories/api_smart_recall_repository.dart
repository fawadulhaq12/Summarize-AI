import 'dart:convert';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../flashcards/domain/models/flashcard_model.dart';
import '../../../flashcards/domain/scheduler/flashcard_scheduler.dart';
import '../../../study/data/api_learning_practice_repository.dart';
import '../../domain/models/notification_preference_model.dart';
import '../../domain/models/recall_item_model.dart';
import '../../domain/repositories/smart_recall_repository.dart';
import '../../domain/services/adaptive_spaced_repetition_scheduler.dart';
import 'local_topic_recall_store.dart';

class ApiSmartRecallRepository implements SmartRecallRepository {
  ApiSmartRecallRepository(this.client, this.storage, this.owner)
    : _practice = ApiLearningPracticeRepository(client);

  final DioClient client;
  final StorageService storage;
  final String? owner;
  final ApiLearningPracticeRepository _practice;
  final Map<String, FlashcardModel> _cards = {};
  LocalTopicRecallStore get _topics => LocalTopicRecallStore(storage, owner);

  String get _settingsKey => 'smart_recall_preferences.$owner';

  RecallItemModel _item(FlashcardModel card, String title) => RecallItemModel(
    id: card.id,
    type: RecallItemType.flashcard,
    title: card.front,
    body: card.back,
    subjectId: card.documentId,
    subjectName: title,
    documentId: card.documentId,
    documentTitle: title,
    flashcardId: card.id,
    dueDate: card.nextReviewDate,
    intervalDays: card.intervalDays,
    repetitions: card.repetitionCount,
    easeFactor: card.easeFactor,
  );

  @override
  Future<List<RecallItemModel>> getAllItems() async {
    if (owner == null) return [];
    final response = await client.dio.get('/practice/flashcards');
    final result = <RecallItemModel>[];
    _cards.clear();
    for (final deck in response.data as List) {
      for (final card in _practice.decodeDeck(deck)) {
        _cards[card.id] = card;
        result.add(_item(card, deck['title'] as String));
      }
    }
    return [...result, ..._topics.items()];
  }

  @override
  Future<List<RecallItemModel>> getDueItems({String? subjectId}) async =>
      (await getAllItems())
          .where(
            (item) =>
                item.isDueToday &&
                (subjectId == null || item.subjectId == subjectId),
          )
          .toList();

  @override
  Future<List<RecallItemModel>> getWeakConcepts() async =>
      (await getAllItems()).where((item) => item.easeFactor < 2).toList();

  @override
  Future<NotificationPreferenceModel> getPreferences() async {
    if (owner == null) return const NotificationPreferenceModel();
    final saved = storage.getString(_settingsKey);
    if (saved == null) return const NotificationPreferenceModel();
    final data = jsonDecode(saved) as Map<String, dynamic>;
    return NotificationPreferenceModel(
      dailyNotificationCount: data['count'] as int,
      minIntervalMinutes: data['interval'] as int,
      activeHoursStartHour: data['start'] as int,
      activeHoursEndHour: data['end'] as int,
      learningMode: RecallLearningMode.values.byName(data['mode'] as String),
      adaptiveRevisionEnabled: data['adaptive'] as bool,
      quietHoursEnabled: data['quiet'] as bool,
      focusedSubjectId: data['subject'] as String?,
      isPaused: data['paused'] as bool,
    );
  }

  @override
  Future<void> updatePreferences(
    NotificationPreferenceModel preferences,
  ) async {
    if (owner == null) throw StateError('Sign in to save your preferences.');
    if (!preferences.isValidSchedule) {
      throw StateError('Choose valid study hours and notification frequency.');
    }
    final saved = await storage.setString(
      _settingsKey,
      jsonEncode({
        'count': preferences.dailyNotificationCount,
        'interval': preferences.minIntervalMinutes,
        'start': preferences.activeHoursStartHour,
        'end': preferences.activeHoursEndHour,
        'mode': preferences.learningMode.name,
        'adaptive': preferences.adaptiveRevisionEnabled,
        'quiet': preferences.quietHoursEnabled,
        'subject': preferences.focusedSubjectId,
        'paused': preferences.isPaused,
      }),
    );
    if (!saved) throw StateError('Could not save recall preferences.');
  }

  @override
  Future<void> togglePause(bool isPaused) async =>
      updatePreferences((await getPreferences()).copyWith(isPaused: isPaused));

  @override
  Future<RecallItemModel> submitReview({
    required String itemId,
    required RecallRating rating,
  }) async {
    final topic = _topics
        .items()
        .where((item) => item.id == itemId)
        .firstOrNull;
    if (topic != null) {
      final reviewed = const AdaptiveSpacedRepetitionScheduler()
          .calculateNextReview(
            currentInterval: topic.intervalDays,
            repetitions: topic.repetitions,
            currentEaseFactor: topic.easeFactor,
            rating: rating,
          );
      final updated = topic.copyWith(
        dueDate: reviewed.nextDueDate,
        intervalDays: reviewed.nextIntervalDays,
        repetitions: reviewed.repetitions,
        easeFactor: reviewed.nextEaseFactor,
        lastReviewedAt: DateTime.now(),
      );
      await _topics.save(
        _topics
            .items()
            .map((item) => item.id == itemId ? updated : item)
            .toList(),
      );
      return updated;
    }
    final items = await getAllItems();
    final item = items.where((item) => item.id == itemId).firstOrNull;
    final card = _cards[itemId];
    if (item == null || card == null) {
      throw StateError('Recall item not found.');
    }
    final reviewed = const RuleBasedFlashcardScheduler().scheduleNextReview(
      card,
      FlashcardReviewFeedback.values.byName(rating.name),
    );
    await _practice.saveFlashcard(reviewed);
    return _item(reviewed, item.documentTitle);
  }

  @override
  Future<void> addItems(List<RecallItemModel> items) async {
    final actual = (await getAllItems()).map((item) => item.id).toSet();
    if (items.any((item) => !actual.contains(item.id))) {
      throw StateError('Generate learning cards from a document first.');
    }
  }
}
