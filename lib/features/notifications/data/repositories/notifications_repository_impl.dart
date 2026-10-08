import '../../../../app/router/route_paths.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notifications_repository.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  List<NotificationEntity> _notifications = [
    NotificationEntity(
      id: 'notif_1',
      title: 'Study Reminder: Machine Learning',
      message:
          'Time for your scheduled 20 MCQs review session on Neural Networks.',
      type: NotificationType.study,
      timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
      isRead: false,
      actionRoute: '/documents/doc-1/mcq-generator',
    ),
    NotificationEntity(
      id: 'notif_2',
      title: 'Task Due Soon',
      message: 'Biology Chapter 5 summary review is due today at 5:00 PM.',
      type: NotificationType.task,
      timestamp: DateTime.now().subtract(const Duration(hours: 1)),
      isRead: false,
      actionRoute: RoutePaths.tasks,
    ),
    NotificationEntity(
      id: 'notif_3',
      title: 'Document Summary Ready',
      message:
          'AI has finished summarizing "Machine Learning Notes.pdf" (12 pages).',
      type: NotificationType.document,
      timestamp: DateTime.now().subtract(const Duration(hours: 3)),
      isRead: false,
      actionRoute: RoutePaths.documents,
    ),
    NotificationEntity(
      id: 'notif_4',
      title: 'Weekly Learning Streak 🔥',
      message:
          'Congratulations! You have completed study sessions for 2 consecutive days.',
      type: NotificationType.system,
      timestamp: DateTime.now().subtract(const Duration(days: 1)),
      isRead: true,
      actionRoute: RoutePaths.home,
    ),
    NotificationEntity(
      id: 'notif_5',
      title: 'Plagiarism Scan Completed',
      message:
          'Document scan report for "AI Research Paper" finished with 18% similarity score.',
      type: NotificationType.document,
      timestamp: DateTime.now().subtract(const Duration(days: 2)),
      isRead: true,
      actionRoute: RoutePaths.plagiarism,
    ),
  ];

  @override
  Future<List<NotificationEntity>> getNotifications() async {
    await Future.delayed(const Duration(milliseconds: 300));
    return List.unmodifiable(_notifications);
  }

  @override
  Future<void> markAsRead(String id) async {
    _notifications = _notifications.map((n) {
      if (n.id == id) {
        return n.copyWith(isRead: true);
      }
      return n;
    }).toList();
  }

  @override
  Future<void> markAllAsRead() async {
    _notifications = _notifications
        .map((n) => n.copyWith(isRead: true))
        .toList();
  }

  @override
  Future<void> deleteNotification(String id) async {
    _notifications = _notifications.where((n) => n.id != id).toList();
  }
}
