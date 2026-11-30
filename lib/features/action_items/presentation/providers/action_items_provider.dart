import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../tasks/domain/models/task_model.dart';
import '../../../tasks/presentation/providers/tasks_provider.dart';
import '../../data/repositories/mock_action_items_repository.dart';
import '../../domain/models/action_item_model.dart';
import '../../domain/repositories/action_items_repository.dart';

final actionItemsRepositoryProvider = Provider<ActionItemsRepository>((ref) {
  return MockActionItemsRepository();
});

class ActionItemsState {
  final bool isLoading;
  final List<ActionItem> items;
  final String? error;

  const ActionItemsState({
    this.isLoading = false,
    this.items = const [],
    this.error,
  });

  ActionItemsState copyWith({
    bool? isLoading,
    List<ActionItem>? items,
    String? error,
  }) {
    return ActionItemsState(
      isLoading: isLoading ?? this.isLoading,
      items: items ?? this.items,
      error: error,
    );
  }

  List<ActionItem> get selectedItems =>
      items.where((i) => i.isSelected).toList();
  bool get hasSelection => items.any((i) => i.isSelected);
  bool get allSelected => items.isNotEmpty && items.every((i) => i.isSelected);
}

class ActionItemsNotifier extends StateNotifier<ActionItemsState> {
  final Ref _ref;

  ActionItemsNotifier(this._ref) : super(const ActionItemsState());

  Future<void> extract({
    required String summaryId,
    required String content,
    String? documentTitle,
    List<String>? keyPoints,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      if (keyPoints != null && keyPoints.isNotEmpty) {
        final items = keyPoints.asMap().entries.map((e) {
          final idx = e.key + 1;
          final point =
              e.value.replaceAll(RegExp(r'^[•\-\*\#\d\.\s]+'), '').trim();
          final priority = idx == 1
              ? ActionItemPriority.high
              : (idx <= 3
                  ? ActionItemPriority.medium
                  : ActionItemPriority.low);
          return ActionItem(
            id: 'act-${DateTime.now().millisecondsSinceEpoch}-$idx',
            summaryId: summaryId,
            title: point.length > 60 ? '${point.substring(0, 57)}...' : point,
            description: 'Actionable takeaway: "$point"',
            priority: priority,
            deadline: null,
            status: ActionItemStatus.proposed,
            isSelected: true,
            sourceReference: ActionItemSourceReference(
              section: documentTitle != null
                  ? 'From $documentTitle'
                  : 'Key Point #$idx',
              excerpt:
                  point.length > 80 ? '${point.substring(0, 77)}...' : point,
            ),
          );
        }).toList();
        state = state.copyWith(isLoading: false, items: items);
        return;
      }

      final repo = _ref.read(actionItemsRepositoryProvider);
      final items = await repo.extractActionItems(
        summaryId: summaryId,
        content: content,
        documentTitle: documentTitle,
      );
      state = state.copyWith(isLoading: false, items: items);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Extraction failed: $e');
    }
  }

  void toggleSelection(String itemId) {
    final updated = state.items.map((item) {
      if (item.id == itemId) {
        return item.copyWith(isSelected: !item.isSelected);
      }
      return item;
    }).toList();
    state = state.copyWith(items: updated);
  }

  void setAllSelected(bool selected) {
    final updated = state.items.map((item) {
      return item.copyWith(isSelected: selected);
    }).toList();
    state = state.copyWith(items: updated);
  }

  void updateItem(ActionItem updatedItem) {
    final updated = state.items.map((item) {
      return item.id == updatedItem.id ? updatedItem : item;
    }).toList();
    state = state.copyWith(items: updated);

    final repo = _ref.read(actionItemsRepositoryProvider);
    repo.updateActionItem(updatedItem);
  }

  Future<int> convertApprovedToTasks() async {
    final selected = state.selectedItems;
    if (selected.isEmpty) return 0;

    final tasksNotifier = _ref.read(tasksNotifierProvider.notifier);
    final repo = _ref.read(actionItemsRepositoryProvider);

    for (final item in selected) {
      TaskPriority taskPriority;
      switch (item.priority) {
        case ActionItemPriority.high:
          taskPriority = TaskPriority.high;
          break;
        case ActionItemPriority.medium:
          taskPriority = TaskPriority.medium;
          break;
        case ActionItemPriority.low:
          taskPriority = TaskPriority.low;
          break;
      }

      final dueDate =
          item.deadline ?? DateTime.now().add(const Duration(days: 3));

      await tasksNotifier.createTask(
        title: item.title,
        description: item.description,
        category: 'Action Item',
        priority: taskPriority,
        dueDate: dueDate,
      );
    }

    final convertedIds = selected.map((i) => i.id).toList();
    await repo.markConverted(convertedIds);

    final updated = state.items.map((item) {
      if (convertedIds.contains(item.id)) {
        return item.copyWith(
          status: ActionItemStatus.converted,
          isSelected: false,
        );
      }
      return item;
    }).toList();

    state = state.copyWith(items: updated);
    _ref.invalidate(pendingActionItemsProvider);
    return selected.length;
  }
}

final actionItemsNotifierProvider =
    StateNotifierProvider.family<ActionItemsNotifier, ActionItemsState, String>(
      (ref, summaryId) {
        return ActionItemsNotifier(ref);
      },
    );

final pendingActionItemsProvider = FutureProvider<List<ActionItem>>((
  ref,
) async {
  final repo = ref.watch(actionItemsRepositoryProvider);
  return repo.getPendingActionItems();
});
