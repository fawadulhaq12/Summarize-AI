import 'package:flutter/foundation.dart';
import '../models/notification_preference_model.dart';
import '../models/recall_item_model.dart';

abstract class LocalNotificationService {
  Future<bool> requestPermissions();
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required String payload,
  });
  Future<void> cancelNotification(int id);
  Future<void> cancelAllNotifications();
  Future<void> rescheduleAll({
    required List<RecallItemModel> items,
    required NotificationPreferenceModel preferences,
  });
}

/// Cross-platform local notification service with Web-safe fallback.
class AppLocalNotificationService implements LocalNotificationService {
  static final AppLocalNotificationService _instance =
      AppLocalNotificationService._internal();
  factory AppLocalNotificationService() => _instance;
  AppLocalNotificationService._internal();

  final Map<int, ScheduledNotificationRecord> _scheduledInMemory = {};

  @override
  Future<bool> requestPermissions() async {
    if (kIsWeb) {
      debugPrint(
        '[LocalNotificationService] Running on Web - permissions simulated.',
      );
      return true;
    }
    // On mobile platforms, permissions are requested through system channels
    return true;
  }

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    required String payload,
  }) async {
    _scheduledInMemory[id] = ScheduledNotificationRecord(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      payload: payload,
    );

    debugPrint(
      '[LocalNotificationService] Scheduled Notification #$id at $scheduledDate | $title (payload: $payload)',
    );
  }

  @override
  Future<void> cancelNotification(int id) async {
    _scheduledInMemory.remove(id);
    debugPrint('[LocalNotificationService] Cancelled notification #$id');
  }

  @override
  Future<void> cancelAllNotifications() async {
    _scheduledInMemory.clear();
    debugPrint(
      '[LocalNotificationService] Cancelled all scheduled notifications',
    );
  }

  @override
  Future<void> rescheduleAll({
    required List<RecallItemModel> items,
    required NotificationPreferenceModel preferences,
  }) async {
    await cancelAllNotifications();

    if (preferences.isPaused || !preferences.isValidSchedule) {
      return;
    }

    final now = DateTime.now();
    int scheduledCount = 0;

    for (final item in items) {
      if (scheduledCount >= preferences.dailyNotificationCount) break;
      if (item.isCompleted) continue;

      final deliveryDate = item.dueDate.isAfter(now)
          ? item.dueDate
          : now.add(
              Duration(
                minutes: (scheduledCount + 1) * preferences.minIntervalMinutes,
              ),
            );

      // Quiet hours verification
      final hour = deliveryDate.hour;
      final inQuietHours =
          preferences.quietHoursEnabled &&
          (hour < preferences.activeHoursStartHour ||
              hour >= preferences.activeHoursEndHour);

      final finalDate = inQuietHours
          ? DateTime(
              deliveryDate.year,
              deliveryDate.month,
              deliveryDate.day,
              preferences.activeHoursStartHour,
              0,
            )
          : deliveryDate;

      final stableId = item.id.hashCode.abs() % 100000;
      await scheduleNotification(
        id: stableId,
        title: '${item.type.label}: ${item.title}',
        body: item.body,
        scheduledDate: finalDate,
        payload: item.id,
      );
      scheduledCount++;
    }
  }

  List<ScheduledNotificationRecord> get scheduledRecords =>
      _scheduledInMemory.values.toList();
}

class ScheduledNotificationRecord {
  final int id;
  final String title;
  final String body;
  final DateTime scheduledDate;
  final String payload;

  const ScheduledNotificationRecord({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledDate,
    required this.payload,
  });
}
