import '../models/action_item_model.dart';

abstract class ActionItemsRepository {
  /// Extract proposed action items from a summary
  Future<List<ActionItem>> extractActionItems({
    required String summaryId,
    required String content,
    String? documentTitle,
  });

  /// Get currently proposed or pending action items awaiting user review
  Future<List<ActionItem>> getPendingActionItems();

  /// Update an action item (title, description, priority, deadline, status)
  Future<void> updateActionItem(ActionItem item);

  /// Mark action items as converted
  Future<void> markConverted(List<String> actionItemIds);
}
