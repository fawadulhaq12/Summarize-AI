import '../models/notification_preference_model.dart';
import '../models/recall_item_model.dart';

abstract class SmartRecallRepository {
  Future<List<RecallItemModel>> getAllItems();
  Future<List<RecallItemModel>> getDueItems({String? subjectId});
  Future<List<RecallItemModel>> getWeakConcepts();
  Future<NotificationPreferenceModel> getPreferences();
  Future<void> updatePreferences(NotificationPreferenceModel preferences);
  Future<RecallItemModel> submitReview({
    required String itemId,
    required RecallRating rating,
  });
  Future<void> togglePause(bool isPaused);
  Future<void> addItems(List<RecallItemModel> items);
}
