import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/network/api_endpoints.dart';
import '../models/review_event_model.dart';
import 'device_timezone_stub.dart'
    if (dart.library.js_interop) 'device_timezone_web.dart';

class StudyReminders {
  static const channel = MethodChannel('summarizeai/study_reminders');
  static const fixturePreview = kDebugMode && bool.fromEnvironment('STUDY_ANDROID_FIXTURE_PREVIEW');
  static bool get supported => isAndroidDevice;

  static Future<String> timezone() async {
    if (supported) {
      final zone = await channel.invokeMethod<String>('timezone');
      if (zone != null) return zone;
    }
    final browser = browserTimezone();
    if (browser != null) return browser;
    final minutes = DateTime.now().timeZoneOffset.inMinutes;
    final absolute = minutes.abs();
    return 'UTC${minutes < 0 ? '-' : '+'}'
        '${(absolute ~/ 60).toString().padLeft(2, '0')}:'
        '${(absolute % 60).toString().padLeft(2, '0')}';
  }

  static Future<bool> requestPermission() async =>
      supported && (await channel.invokeMethod<bool>('permission') ?? false);

  static Future<void> setOwner(String? owner) async {
    if (supported) await channel.invokeMethod<void>('studyOwner', owner);
  }

  static DateTime expiration(ReviewEventModel event) {
    final date = event.scheduledDateTime.toLocal();
    return event.reminderExpiresAt ??
        DateTime(date.year, date.month, date.day + 1);
  }

  static Future<void> reconcile(
    List<ReviewEventModel> events, {
    required bool enabled,
  }) async {
    if (!supported) return;
    final now = DateTime.now();
    final sessions = [
        for (final item in events)
          if (enabled &&
              item.reminders &&
              item.planStatus == 'active' &&
              item.status != ReviewSessionStatus.completed &&
              item.notification != null &&
              expiration(item).isAfter(now) &&
              expiration(item).isAfter(item.scheduledDateTime))
            {
              'material': item.notification,
              'id': item.id,
              'planId': item.planId,
              'at': item.scheduledDateTime.millisecondsSinceEpoch,
              'expiresAt': expiration(item).millisecondsSinceEpoch,
              'deliveryDeadline': (item.reminderDeliveryDeadline ?? expiration(item)).millisecondsSinceEpoch,
              'title': '${item.documentTitle} · ${item.mode.label}',
              'mode': item.mode.name,
            },
    ];
    await channel.invokeMethod<void>('replace', {
      'baseUrl': ApiEndpoints.baseUrl,
      'sessions': sessions,
    });
    if (fixturePreview && sessions.any((session) => (session['title'] as String).startsWith('Fixture — '))) {
      await channel.invokeMethod<void>('fixturePreview');
    }
  }
}
