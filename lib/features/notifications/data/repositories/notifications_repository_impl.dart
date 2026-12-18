import 'dart:convert';
import '../../../../core/storage/storage_service.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl({
    required this.load,
    required this.storage,
    required this.owner,
  });

  final Future<List<NotificationEntity>> Function() load;
  final StorageService storage;
  final String? owner;

  String _key(String state) => 'notification_history.$owner.$state';
  Set<String> _read(String state) {
    if (owner == null) return {};
    final saved = storage.getString(_key(state));
    return saved == null ? {} : Set<String>.from(jsonDecode(saved) as List);
  }

  Future<void> _save(String state, Set<String> ids) async {
    if (owner == null) return;
    if (!await storage.setString(_key(state), jsonEncode(ids.toList()))) {
      throw StateError('Could not save notification history.');
    }
  }

  @override
  Future<List<NotificationEntity>> getNotifications() async {
    if (owner == null) return [];
    final read = _read('read');
    final hidden = _read('hidden');
    return (await load())
        .where((item) => !hidden.contains(item.id))
        .map(
          (item) =>
              item.copyWith(isRead: item.isRead || read.contains(item.id)),
        )
        .toList();
  }

  @override
  Future<void> markAsRead(String id) async =>
      _save('read', {..._read('read'), id});

  @override
  Future<void> markAllAsRead() async => _save('read', {
    ..._read('read'),
    ...(await getNotifications()).map((item) => item.id),
  });

  @override
  Future<void> deleteNotification(String id) async =>
      _save('hidden', {..._read('hidden'), id});
}
