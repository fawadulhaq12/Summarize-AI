import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/study_notifications_repository.dart';
import '../../domain/entities/notification_entity.dart';

final notificationFilterProvider = StateProvider<NotificationFilter>(
  (ref) => NotificationFilter.all,
);

final notificationsListProvider =
    AsyncNotifierProvider<NotificationsNotifier, List<NotificationEntity>>(() {
      return NotificationsNotifier();
    });

class NotificationsNotifier extends AsyncNotifier<List<NotificationEntity>> {
  bool _updating = false;
  Object? _loadedRepository;
  bool hasLoadedRepository(Object repository) =>
      identical(repository, _loadedRepository);
  @override
  Future<List<NotificationEntity>> build() async {
    final repo = ref.watch(notificationsRepositoryProvider);
    if (repo is StudyNotificationsRepository &&
        ref.watch(
              authNotifierProvider.select((state) => state.valueOrNull?.id),
            ) ==
            null) {
      _loadedRepository = repo;
      return [];
    }
    final notifications = await repo.getNotifications();
    if (identical(repo, ref.read(notificationsRepositoryProvider))) {
      _loadedRepository = repo;
    }
    final unique = <String, NotificationEntity>{};
    for (final item in notifications) {
      final previous = unique[item.id];
      if (previous == null || item.timestamp.isAfter(previous.timestamp)) {
        unique[item.id] = item.copyWith(
          isRead: item.isRead || (previous?.isRead ?? false),
        );
      } else if (item.isRead) {
        unique[item.id] = previous.copyWith(isRead: true);
      }
    }
    return unique.values.toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  Future<void> markAsRead(String id) => _markRead(id);

  Future<void> markAsUnread(String id) => _markRead(id, read: false);

  Future<void> markAllAsRead() => _markRead(null);

  Future<void> _markRead(String? id, {bool read = true}) async {
    final current = state.valueOrNull;
    if (current == null || _updating) return;
    bool matches(NotificationEntity item) =>
        !item.timestamp.isAfter(DateTime.now()) &&
        item.isRead != read &&
        (id == null || id == item.id);
    if (!current.any(matches)) return;
    final repo = ref.read(notificationsRepositoryProvider);
    if (!hasLoadedRepository(repo)) return;
    _updating = true;
    state = AsyncData(
      current
          .map((item) => matches(item) ? item.copyWith(isRead: read) : item)
          .toList(),
    );
    try {
      if (id == null) {
        await repo.markAllAsRead();
      } else if (read) {
        await repo.markAsRead(id);
      } else {
        await repo.markAsUnread(id);
      }
    } catch (_) {
      if (identical(repo, ref.read(notificationsRepositoryProvider))) {
        state = AsyncData(current);
        ref.invalidateSelf();
      }
      rethrow;
    } finally {
      _updating = false;
    }
  }

  Future<void> deleteNotification(String id) async {
    if (_updating) return;
    final repo = ref.read(notificationsRepositoryProvider);
    if (!hasLoadedRepository(repo)) return;
    _updating = true;
    try {
      await repo.deleteNotification(id);
      if (identical(repo, ref.read(notificationsRepositoryProvider))) {
        state = AsyncValue.data(
          state.valueOrNull?.where((n) => n.id != id).toList() ?? [],
        );
      }
    } finally {
      _updating = false;
    }
  }
}

final filteredNotificationsProvider = Provider<List<NotificationEntity>>((ref) {
  final repository = ref.watch(notificationsRepositoryProvider);
  final state = ref.watch(notificationsListProvider);
  if (!ref
      .read(notificationsListProvider.notifier)
      .hasLoadedRepository(repository)) {
    return [];
  }
  final notifs = (state.valueOrNull ?? <NotificationEntity>[])
      .where((item) => !item.timestamp.isAfter(DateTime.now()))
      .toList();
  final filter = ref.watch(notificationFilterProvider);

  switch (filter) {
    case NotificationFilter.all:
      return notifs;
    case NotificationFilter.unread:
      return notifs.where((item) => item.isUnread).toList();
    case NotificationFilter.study:
      return notifs
          .where(
            (n) =>
                n.type == NotificationType.study ||
                n.type == NotificationType.document,
          )
          .toList();
    case NotificationFilter.tasks:
      return notifs.where((n) => n.type == NotificationType.task).toList();
    case NotificationFilter.system:
      return notifs.where((n) => n.type == NotificationType.system).toList();
  }
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final repo = ref.watch(notificationsRepositoryProvider);
  final state = ref.watch(notificationsListProvider);
  if (!ref.read(notificationsListProvider.notifier).hasLoadedRepository(repo)) {
    return 0;
  }
  final notifs = state.valueOrNull ?? [];
  return notifs.where((n) => n.isUnread).length;
});
