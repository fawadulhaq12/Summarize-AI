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
  @override
  Future<List<NotificationEntity>> build() async {
    final repo = ref.watch(notificationsRepositoryProvider);
    if (repo is StudyNotificationsRepository &&
        ref.watch(authNotifierProvider.select((state) => state.valueOrNull?.id)) == null) {
      return [];
    }
    return await repo.getNotifications();
  }

  Future<void> markAsRead(String id) async {
    final repo = ref.read(notificationsRepositoryProvider);
    await repo.markAsRead(id);
    state = AsyncValue.data(
      state.value
              ?.map((n) => n.id == id ? n.copyWith(isRead: true) : n)
              .toList() ??
          [],
    );
  }

  Future<void> markAllAsRead() async {
    final repo = ref.read(notificationsRepositoryProvider);
    await repo.markAllAsRead();
    state = AsyncValue.data(
      state.value?.map((n) => n.copyWith(isRead: true)).toList() ?? [],
    );
  }

  Future<void> deleteNotification(String id) async {
    final repo = ref.read(notificationsRepositoryProvider);
    await repo.deleteNotification(id);
    state = AsyncValue.data(
      state.value?.where((n) => n.id != id).toList() ?? [],
    );
  }
}

final filteredNotificationsProvider = Provider<List<NotificationEntity>>((ref) {
  final notifs = ref.watch(notificationsListProvider).valueOrNull ?? [];
  final filter = ref.watch(notificationFilterProvider);

  switch (filter) {
    case NotificationFilter.all:
      return notifs;
    case NotificationFilter.study:
      return notifs.where((n) => n.type == NotificationType.study).toList();
    case NotificationFilter.tasks:
      return notifs.where((n) => n.type == NotificationType.task).toList();
    case NotificationFilter.system:
      return notifs
          .where(
            (n) =>
                n.type == NotificationType.system ||
                n.type == NotificationType.document,
          )
          .toList();
  }
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifs = ref.watch(notificationsListProvider).valueOrNull ?? [];
  return notifs.where((n) => !n.isRead).length;
});
