import 'dart:convert';
import '../../../../core/utils/record_id.dart';
import '../../../../core/storage/storage_service.dart';
import '../../domain/models/action_item_model.dart';
import '../../domain/repositories/action_items_repository.dart';

class SourceActionItemsRepository implements ActionItemsRepository {
  SourceActionItemsRepository(this.storage, this.owner);
  final StorageService storage;
  final String? owner;

  String get _key => 'action_item_drafts.$owner';
  List<ActionItem> _read() {
    if (owner == null) return [];
    final saved = storage.getString(_key);
    if (saved == null) return [];
    return (jsonDecode(saved) as List).map((value) {
      final row = value as Map<String, dynamic>;
      return ActionItem(
        id: row['id'] as String,
        summaryId: row['summary'] as String,
        title: row['title'] as String,
        description: row['description'] as String?,
        priority: ActionItemPriority.values.byName(row['priority'] as String),
        deadline: DateTime.tryParse(row['deadline'] as String? ?? ''),
        status: ActionItemStatus.values.byName(row['status'] as String),
        isSelected: row['selected'] == true,
        sourceReference: ActionItemSourceReference(
          section: row['section'] as String,
          excerpt: row['excerpt'] as String,
        ),
      );
    }).toList();
  }

  Future<void> _store(List<ActionItem> items) async {
    if (owner == null) throw StateError('Sign in to save action items.');
    final saved = await storage.setString(
      _key,
      jsonEncode(
        items
            .map(
              (item) => {
                'id': item.id,
                'summary': item.summaryId,
                'title': item.title,
                'description': item.description,
                'priority': item.priority.name,
                'deadline': item.deadline?.toIso8601String(),
                'status': item.status.name,
                'selected': item.isSelected,
                'section': item.sourceReference?.section ?? '',
                'excerpt': item.sourceReference?.excerpt ?? '',
              },
            )
            .toList(),
      ),
    );
    if (!saved) throw StateError('Could not save action item drafts.');
  }

  @override
  Future<List<ActionItem>> extractActionItems({
    required String summaryId,
    required String content,
    String? documentTitle,
  }) async {
    final all = _read();
    final existing = all.where((item) => item.summaryId == summaryId).toList();
    if (existing.isNotEmpty) {
      return existing
          .where((item) => !item.isConverted && !item.isDismissed)
          .toList();
    }
    final actions = RegExp(
      r'^(?:action item\s*:|(?:please\s+)?(?:review|complete|submit|prepare|schedule|read|write|practice|revise|compare|implement|verify|calculate|evaluate|identify|discuss|send|update)\b)',
      caseSensitive: false,
    );
    final generated = <ActionItem>[];
    for (final sentence in content.split(RegExp(r'\n+|(?<=[.!?])\s+'))) {
      final text = sentence.replaceFirst(RegExp(r'^[•*#\-\d.\s]+'), '').trim();
      if (!actions.hasMatch(text) || text.length < 10) continue;
      if (generated.any((item) => item.sourceReference?.excerpt == text)) continue;
      final id = newRecordId();
      generated.add(
        ActionItem(
          id: id,
          summaryId: summaryId,
          title: text.length > 250 ? text.substring(0, 250) : text,
          description: text,
          sourceReference: ActionItemSourceReference(
            section: documentTitle ?? 'Summary',
            excerpt: text,
          ),
        ),
      );
    }
    if (generated.isNotEmpty) await _store([...all, ...generated]);
    return generated;
  }

  @override
  Future<List<ActionItem>> getPendingActionItems() async =>
      _read().where((item) => !item.isConverted && !item.isDismissed).toList();

  @override
  Future<void> updateActionItem(ActionItem item) async =>
      _store([..._read().where((old) => old.id != item.id), item]);

  @override
  Future<void> markConverted(List<String> actionItemIds) async => _store(
    _read()
        .map(
          (item) => actionItemIds.contains(item.id)
              ? item.copyWith(
                  status: ActionItemStatus.converted,
                  isSelected: false,
                )
              : item,
        )
        .toList(),
  );
}
