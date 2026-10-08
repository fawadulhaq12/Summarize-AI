import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/notifications/data/repositories/notifications_repository_impl.dart';

void main() {
  late NotificationsRepositoryImpl repo;

  setUp(() {
    repo = NotificationsRepositoryImpl();
  });

  test('Loads mock notifications', () async {
    final notifs = await repo.getNotifications();
    expect(notifs.isNotEmpty, isTrue);
  });

  test('Marks notification as read', () async {
    final notifs = await repo.getNotifications();
    final firstUnread = notifs.firstWhere((n) => !n.isRead);

    await repo.markAsRead(firstUnread.id);
    final updated = await repo.getNotifications();
    final item = updated.firstWhere((n) => n.id == firstUnread.id);
    expect(item.isRead, isTrue);
  });

  test('Marks all notifications as read', () async {
    await repo.markAllAsRead();
    final notifs = await repo.getNotifications();
    expect(notifs.every((n) => n.isRead), isTrue);
  });

  test('Deletes notification', () async {
    final notifs = await repo.getNotifications();
    final idToDelete = notifs.first.id;

    await repo.deleteNotification(idToDelete);
    final remaining = await repo.getNotifications();
    expect(remaining.any((n) => n.id == idToDelete), isFalse);
  });
}
