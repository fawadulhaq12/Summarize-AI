import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:summarizeai/features/notifications/domain/entities/notification_entity.dart';

void main() {
  late NotificationsRepositoryImpl repo;

  TestWidgetsFlutterBinding.ensureInitialized();
  late StorageService storage;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await StorageService.init();
    repo = NotificationsRepositoryImpl(
      owner: 'test-user',
      storage: storage,
      load: () async => [
        NotificationEntity(
          id: 'actual-task:1',
          title: 'Test reminder',
          message: 'Review circuits',
          type: NotificationType.task,
          timestamp: DateTime(2025),
        ),
        NotificationEntity(
          id: 'actual-summary:1',
          title: 'Summary ready',
          message: 'Circuits',
          type: NotificationType.document,
          timestamp: DateTime(2025),
        ),
      ],
    );
  });

  test('Loads only supplied owner-specific notifications', () async {
    final notifs = await repo.getNotifications();
    expect(notifs.isNotEmpty, isTrue);
    expect(notifs.length, 2);
    final empty = NotificationsRepositoryImpl(
      owner: 'other-user',
      storage: storage,
      load: () async => [],
    );
    expect(await empty.getNotifications(), isEmpty);
  });

  test('Marks notification as read', () async {
    final notifs = await repo.getNotifications();
    final firstUnread = notifs.firstWhere((n) => !n.isRead);

    await repo.markAsRead(firstUnread.id);
    final updated = await repo.getNotifications();
    final item = updated.firstWhere((n) => n.id == firstUnread.id);
    expect(item.isRead, isTrue);
    await repo.markAsUnread(firstUnread.id);
    expect(
      (await repo.getNotifications())
          .firstWhere((n) => n.id == firstUnread.id)
          .isRead,
      isFalse,
    );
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
