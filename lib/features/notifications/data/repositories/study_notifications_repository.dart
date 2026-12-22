import '../../../study_plan/data/repositories/api_study_plan_repository.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notifications_repository.dart';

class StudyNotificationsRepository implements NotificationsRepository {
  StudyNotificationsRepository(this._study, this._other);
  final ApiStudyPlanRepository _study;
  final NotificationsRepository _other;

  @override
  Future<List<NotificationEntity>> getNotifications() async {
    final results = await Future.wait([
      _study.getHistory(),
      _other.getNotifications(),
    ]);
    final study = results[0];
    final alerts = results[1];
    return [
      ...study,
      ...alerts.where((alert) => alert.type != NotificationType.study),
    ]..sort((first, second) => second.timestamp.compareTo(first.timestamp));
  }

  @override
  Future<void> markAsRead(String id) =>
      id.contains('/') ? _study.updateHistory(id) : _other.markAsRead(id);

  @override
  Future<void> markAsUnread(String id) => id.contains('/')
      ? _study.updateHistory(id, read: false)
      : _other.markAsUnread(id);

  @override
  Future<void> deleteNotification(String id) => id.contains('/')
      ? _study.updateHistory(id, hide: true)
      : _other.deleteNotification(id);

  @override
  Future<void> markAllAsRead() async {
    await Future.wait([_study.markHistoryRead(), _other.markAllAsRead()]);
  }
}
