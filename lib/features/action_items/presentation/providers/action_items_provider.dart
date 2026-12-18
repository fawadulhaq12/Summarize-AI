import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../tasks/domain/models/task_model.dart';
import '../../../tasks/presentation/providers/tasks_provider.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/source_action_items_repository.dart';
import '../../domain/models/action_item_model.dart';
import '../../domain/repositories/action_items_repository.dart';

final actionItemsRepositoryProvider = Provider<ActionItemsRepository>((ref) {
  final owner = ref.watch(authNotifierProvider.select((auth) => auth.valueOrNull?.id));
  return SourceActionItemsRepository(ref.watch(storageServiceProvider), owner);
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
      final repo = _ref.read(actionItemsRepositoryProvider);
      final items = await repo.extractActionItems(
        summaryId: summaryId,
        content: [content, ...?keyPoints].join('\n'),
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

  Future<void> updateItem(ActionItem updatedItem) async {
    final previous = state.items;
    final updated = state.items.map((item) {
      return item.id == updatedItem.id ? updatedItem : item;
    }).toList();
    state = state.copyWith(items: updated);

    final repo = _ref.read(actionItemsRepositoryProvider);
    try {
      await repo.updateActionItem(updatedItem);
    } catch (_) {
      if (mounted) state = state.copyWith(items: previous, error: 'Could not save the action item. Please try again.');
    }
  }

  Future<int> convertApprovedToTasks() async {
    final selected = state.selectedItems.where((item) => !item.isConverted && !item.isDismissed).toList();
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

      final saved = await tasksNotifier.saveTask(TaskModel(
        id: item.id,
        title: item.title,
        description: item.description,
        category: 'Action Item',
        priority: taskPriority,
        dueDate: item.deadline,
      ), editing: false);
      if (saved == null) {
        throw StateError('Could not save an action item as a task. Please retry.');
      }
      await repo.markConverted([item.id]);
      if (mounted) {
        state = state.copyWith(items: state.items.map((old) => old.id == item.id
          ? old.copyWith(status: ActionItemStatus.converted, isSelected: false) : old).toList());
      }
      _ref.invalidate(pendingActionItemsProvider);
    }
    return selected.length;
  }
}

final actionItemsNotifierProvider =
    StateNotifierProvider.family<ActionItemsNotifier, ActionItemsState, String>(
      (ref, summaryId) {
        ref.watch(actionItemsRepositoryProvider);
        return ActionItemsNotifier(ref);
      },
    );

final pendingActionItemsProvider = FutureProvider<List<ActionItem>>((
  ref,
) async {
  final repo = ref.watch(actionItemsRepositoryProvider);
  return repo.getPendingActionItems();
});
