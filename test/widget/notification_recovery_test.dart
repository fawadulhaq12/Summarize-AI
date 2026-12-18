import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/notifications/domain/entities/notification_entity.dart';
import 'package:summarizeai/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:summarizeai/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

class _TimeoutThenRecover implements NotificationsRepository {
  int requests = 0;

  @override
  Future<void> markAsRead(String id) async {}

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> deleteNotification(String id) async {}

  @override
  Future<List<NotificationEntity>> getNotifications() async {
    if (++requests == 1) throw TimeoutException('Notification history');
    return [
      NotificationEntity(
        id: 'study',
        title: 'Review notes',
        message: 'Your study session is ready.',
        type: NotificationType.study,
        timestamp: DateTime(2030),
      ),
    ];
  }
}

void main() {
  testWidgets('a notification timeout leaves the badge usable and allows retry', (
    tester,
  ) async {
    final repository = _TimeoutThenRecover();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Couldn’t load notifications'), findsOneWidget);
    expect(find.text('Review notes'), findsNothing);

    await tester.tap(find.text('Try Again'));
    await tester.pumpAndSettle();
    expect(repository.requests, 2);
    expect(find.text('Notifications (1)'), findsOneWidget);
    expect(find.text('Review notes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
