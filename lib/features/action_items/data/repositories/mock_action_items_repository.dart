import 'dart:async';
import '../../domain/models/action_item_model.dart';
import '../../domain/repositories/action_items_repository.dart';

class MockActionItemsRepository implements ActionItemsRepository {
  final Map<String, List<ActionItem>> _itemsBySummary = {};
  final List<ActionItem> _allPendingItems = [];

  MockActionItemsRepository() {
    _initSamplePendingItems();
  }

  void _initSamplePendingItems() {
    final sampleItems = [
      const ActionItem(
        id: 'act-sample-1',
        summaryId: 'sum-sample-2',
        title: 'Complete Phase 3 Quick Summarizer integration',
        description:
            'Verify multiline text input, validation, and character counter on home dashboard.',
        priority: ActionItemPriority.high,
        deadline: null, // Left null by design
        status: ActionItemStatus.proposed,
        isSelected: true,
        sourceReference: ActionItemSourceReference(
          section: 'Sprint Goals',
          excerpt:
              'Prioritize quick summarizer card directly on home dashboard for 1-tap summarization.',
        ),
      ),
      const ActionItem(
        id: 'act-sample-2',
        summaryId: 'sum-sample-2',
        title: 'Review ModeSwitcher experience toggles',
        description:
            'Ensure switching between Academic Study and Professional Productivity preserves state.',
        priority: ActionItemPriority.medium,
        deadline: null,
        status: ActionItemStatus.proposed,
        isSelected: true,
        sourceReference: ActionItemSourceReference(
          section: 'Experience Personalization',
          excerpt:
              'Implement dual experience mode switching between Academic Study and Professional Productivity.',
        ),
      ),
      const ActionItem(
        id: 'act-sample-3',
        summaryId: 'sum-sample-1',
        title: 'Benchmark gradient descent optimization performance',
        description:
            'Evaluate parameter convergence rates between Adam and SGD optimizers.',
        priority: ActionItemPriority.low,
        deadline: null,
        status: ActionItemStatus.proposed,
        isSelected: false,
        sourceReference: ActionItemSourceReference(
          section: 'Section 1.2: Gradient Descent',
          excerpt:
              'Adaptive optimizers dynamically scale gradient updates to prevent premature divergence.',
          pageNumber: 3,
        ),
      ),
    ];

    _allPendingItems.addAll(sampleItems);
    _itemsBySummary['sum-sample-2'] = [sampleItems[0], sampleItems[1]];
    _itemsBySummary['sum-sample-1'] = [sampleItems[2]];
  }

  @override
  Future<List<ActionItem>> extractActionItems({
    required String summaryId,
    required String content,
    String? documentTitle,
  }) async {
    // Simulate AI extraction latency
    await Future.delayed(const Duration(milliseconds: 500));

    if (_itemsBySummary.containsKey(summaryId)) {
      return List.unmodifiable(_itemsBySummary[summaryId]!);
    }

    final sentences = content
        .split(RegExp(r'(?<=[.!?\n])\s+'))
        .where((s) => s.trim().length > 15)
        .toList();

    final List<ActionItem> generated = [];

    int index = 1;
    for (final sentence in sentences.take(4)) {
      final clean = sentence
          .replaceAll(RegExp(r'^[•\-\*\#\d\.\s]+'), '')
          .trim();
      if (clean.isEmpty) continue;

      final priority = index == 1
          ? ActionItemPriority.high
          : (index == 2 ? ActionItemPriority.medium : ActionItemPriority.low);

      final item = ActionItem(
        id: 'act-${DateTime.now().millisecondsSinceEpoch}-$index',
        summaryId: summaryId,
        title: clean.length > 60 ? '${clean.substring(0, 57)}...' : clean,
        description: 'Extracted from: "$clean"',
        priority: priority,
        deadline: null, // Never invent deadlines unless user specifies
        status: ActionItemStatus.proposed,
        isSelected: true,
        sourceReference: ActionItemSourceReference(
          section: documentTitle != null
              ? 'From $documentTitle'
              : 'Summary Takeaway #$index',
          excerpt: clean.length > 80 ? '${clean.substring(0, 77)}...' : clean,
        ),
      );

      generated.add(item);
      index++;
    }

    if (generated.isEmpty) {
      generated.add(
        ActionItem(
          id: 'act-${DateTime.now().millisecondsSinceEpoch}-1',
          summaryId: summaryId,
          title: 'Review key findings with team or study group',
          description:
              'Follow up on primary takeaways identified in the summary.',
          priority: ActionItemPriority.medium,
          deadline: null,
          status: ActionItemStatus.proposed,
          isSelected: true,
        ),
      );
    }

    _itemsBySummary[summaryId] = generated;
    _allPendingItems.addAll(generated);
    return generated;
  }

  @override
  Future<List<ActionItem>> getPendingActionItems() async {
    await Future.delayed(const Duration(milliseconds: 60));
    return _allPendingItems
        .where((i) => !i.isConverted && !i.isDismissed)
        .toList();
  }

  @override
  Future<void> updateActionItem(ActionItem item) async {
    await Future.delayed(const Duration(milliseconds: 40));
    final idx = _allPendingItems.indexWhere((i) => i.id == item.id);
    if (idx >= 0) {
      _allPendingItems[idx] = item;
    }

    final summaryItems = _itemsBySummary[item.summaryId];
    if (summaryItems != null) {
      final sIdx = summaryItems.indexWhere((i) => i.id == item.id);
      if (sIdx >= 0) {
        summaryItems[sIdx] = item;
      }
    }
  }

  @override
  Future<void> markConverted(List<String> actionItemIds) async {
    await Future.delayed(const Duration(milliseconds: 60));
    for (int i = 0; i < _allPendingItems.length; i++) {
      if (actionItemIds.contains(_allPendingItems[i].id)) {
        _allPendingItems[i] = _allPendingItems[i].copyWith(
          status: ActionItemStatus.converted,
        );
      }
    }

    for (final list in _itemsBySummary.values) {
      for (int i = 0; i < list.length; i++) {
        if (actionItemIds.contains(list[i].id)) {
          list[i] = list[i].copyWith(status: ActionItemStatus.converted);
        }
      }
    }
  }
}
