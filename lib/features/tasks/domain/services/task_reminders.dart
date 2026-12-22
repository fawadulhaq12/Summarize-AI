import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/task_model.dart';

class TaskReminders {
  static const channel = MethodChannel('summarizeai/task_reminders');

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> requestPermission() async {
    if (!supported) return false;
    try {
      return await channel.invokeMethod<bool>('permission') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> history(String owner) async {
    if (!supported) return [];
    try {
      final records =
          await channel.invokeListMethod<dynamic>('history', owner) ?? [];
      return records.map((record) {
        final row = Map<String, dynamic>.from(record as Map);
        return {
          ...row,
          'received_at': DateTime.fromMillisecondsSinceEpoch(
            row['received_ms'] as int,
            isUtc: true,
          ).toIso8601String(),
        };
      }).toList();
    } on MissingPluginException {
      return [];
    }
  }

  static Future<void> reconcile(String? owner, List<TaskModel>? tasks) =>
      channel.invokeMethod<void>('sync', {
        'owner': owner,
        if (tasks != null)
          'tasks': [
            for (final task in tasks)
              if (!task.isCompleted && task.reminderAt != null)
                {
                  'id': task.id,
                  'title': task.title,
                  'at': task.reminderAt!.millisecondsSinceEpoch,
                },
          ],
      });
}
