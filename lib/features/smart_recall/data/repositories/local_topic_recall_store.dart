import 'dart:convert';
import '../../../../core/storage/storage_service.dart';
import '../../domain/models/recall_item_model.dart';

class LocalTopicRecallStore {
  LocalTopicRecallStore(this.storage, this.owner);
  final StorageService storage;
  final String? owner;
  String get _key => 'topic_recall.$owner';

  List<RecallItemModel> items() {
    if (owner == null) return [];
    final saved = storage.getString(_key);
    if (saved == null) return [];
    return (jsonDecode(saved) as List)
        .map(
          (item) => RecallItemModel(
            id: item['id'] as String,
            type: RecallItemType.keyConcept,
            title: item['title'] as String,
            body: item['body'] as String,
            subjectId: item['subject'] as String,
            subjectName: item['subjectName'] as String,
            documentId: item['document'] as String,
            documentTitle: item['documentTitle'] as String,
            dueDate: DateTime.parse(item['due'] as String),
            intervalDays: item['interval'] as int,
            repetitions: item['repetitions'] as int,
            easeFactor: (item['ease'] as num).toDouble(),
          ),
        )
        .toList();
  }

  Future<void> save(List<RecallItemModel> items) async {
    if (owner == null) throw StateError('Sign in to manage recall topics.');
    if (!await storage.setString(
      _key,
      jsonEncode(
        items
            .map(
              (item) => {
                'id': item.id,
                'title': item.title,
                'body': item.body,
                'subject': item.subjectId,
                'subjectName': item.subjectName,
                'document': item.documentId,
                'documentTitle': item.documentTitle,
                'due': item.dueDate.toIso8601String(),
                'interval': item.intervalDays,
                'repetitions': item.repetitions,
                'ease': item.easeFactor,
              },
            )
            .toList(),
      ),
    )) {
      throw StateError('Could not save recall topics.');
    }
  }
}
