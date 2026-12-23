import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/storage/storage_service.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl({
    required this.load,
    required this.storage,
    required this.owner,
    this.remote,
  });

  final Future<List<NotificationEntity>> Function() load;
  final StorageService storage;
  final String? owner;
  final Dio? remote;
  List<NotificationEntity>? _lastLoaded;

  Options get _options => Options(headers: {'X-Notification-Owner': owner});

  Future<void> _writeRemote(
    Iterable<String> ids, {
    bool? read,
    bool? hidden,
    bool onlyIfUnset = false,
  }) async {
    final values = ids.toList();
    for (var start = 0; start < values.length; start += 1000) {
      await remote!.patch(
        '${ApiEndpoints.notifications}/state',
        options: _options,
        data: {
          'ids': values.skip(start).take(1000).toList(),
          if (read != null) 'read': read,
          if (hidden != null) 'hidden': hidden,
          if (onlyIfUnset) 'only_if_unset': true,
        },
      );
    }
  }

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
    final unread = _read('unread');
    final hidden = _read('hidden');
    final items = await load();
    final flags = remote == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(
            (await remote!.get(
                  '${ApiEndpoints.notifications}/state',
                  options: _options,
                )).data
                as Map,
          );
    // Import previously local preferences when no server preference exists.
    if (remote != null) {
      await _writeRemote(
        read.where(
          (id) => (flags[id] as Map?)?['read'] == null && !unread.contains(id),
        ),
        read: true,
        onlyIfUnset: true,
      );
      await _writeRemote(
        unread.where((id) => (flags[id] as Map?)?['read'] == null),
        read: false,
        onlyIfUnset: true,
      );
      await _writeRemote(
        hidden.where((id) => (flags[id] as Map?)?['hidden'] == null),
        hidden: true,
        onlyIfUnset: true,
      );
    }
    _lastLoaded = items
        .where(
          (item) =>
              !((flags[item.id] as Map?)?['hidden'] as bool? ??
                  hidden.contains(item.id)),
        )
        .map(
          (item) => item.copyWith(
            isRead:
                (flags[item.id] as Map?)?['read'] as bool? ??
                (!unread.contains(item.id) &&
                    (item.isRead || read.contains(item.id))),
          ),
        )
        .toList();
    return _lastLoaded!;
  }

  @override
  Future<void> markAsRead(String id) async {
    if (remote != null) return _writeRemote([id], read: true);
    await _save('unread', _read('unread')..remove(id));
    await _save('read', {..._read('read'), id});
  }

  @override
  Future<void> markAsUnread(String id) async {
    if (remote != null) return _writeRemote([id], read: false);
    await _save('read', _read('read')..remove(id));
    await _save('unread', {..._read('unread'), id});
  }

  @override
  Future<void> markAllAsRead() async {
    final ids = (_lastLoaded ?? await getNotifications())
        .where((item) => !item.timestamp.isAfter(DateTime.now()))
        .map((item) => item.id)
        .toSet();
    if (remote != null) return _writeRemote(ids, read: true);
    await _save('unread', _read('unread')..removeAll(ids));
    await _save('read', {..._read('read'), ...ids});
  }

  @override
  Future<void> deleteNotification(String id) async {
    if (remote != null) return _writeRemote([id], hidden: true);
    await _save('hidden', {..._read('hidden'), id});
  }
}
