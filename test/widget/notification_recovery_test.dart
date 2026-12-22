import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/features/notifications/domain/entities/notification_entity.dart';
import 'package:summarizeai/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:summarizeai/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';
import 'package:summarizeai/features/notifications/presentation/providers/notifications_provider.dart';

class _TimeoutThenRecover implements NotificationsRepository {
  int requests = 0;

  @override
  Future<void> markAsUnread(String id) async {}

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
        timestamp: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
    ];
  }
}

void main() {
  testWidgets(
    'a notification timeout leaves the badge usable and allows retry',
    (tester) async {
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
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Review notes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'one shared count excludes future alerts and updates immediately',
    (tester) async {
      final repo = _InboxRepository();
      final container = ProviderContainer(
        overrides: [notificationsRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const NotificationsScreen()),
          GoRoute(
            path: '/study-session',
            builder: (_, _) =>
                const Scaffold(body: Text('Study session opened')),
          ),
          GoRoute(
            path: '/summary/:id',
            builder: (_, state) => Scaffold(
              body: Text('Opened summary ${state.pathParameters['id']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(unreadNotificationsCountProvider), 2);
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();
      expect(find.text('Essay deadline'), findsNothing);
      expect(find.text('Summary ready'), findsOneWidget);
      await tester.tap(find.text('Summary ready'));
      await tester.pumpAndSettle();
      expect(find.text('Opened summary circuits'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      expect(find.text('Essay deadline'), findsOneWidget);
      await tester.tap(find.text('System'));
      await tester.pumpAndSettle();
      expect(find.text('System update'), findsOneWidget);
      await tester.tap(find.text('System update'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unread (2)'));
      await tester.pumpAndSettle();
      expect(find.text('System update'), findsNothing);
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      expect(find.text('Cell membranes'), findsOneWidget);
      expect(find.text('Future session'), findsNothing);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Earlier'), findsOneWidget);

      await tester.tap(find.text('Cell membranes'));
      await tester.pump();
      expect(container.read(unreadNotificationsCountProvider), 1);
      expect(repo.readIds, ['first']);
      repo.pending.complete();
      await tester.pumpAndSettle();
      expect(find.text('Study session opened'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Notifications'), findsOneWidget);

      await tester.tap(find.byTooltip('Mark all as read'));
      await tester.pumpAndSettle();
      expect(container.read(unreadNotificationsCountProvider), 0);
      await container.refresh(notificationsListProvider.future);
      expect(container.read(unreadNotificationsCountProvider), 0);
      await tester.pumpAndSettle();
      final menu = find.descendant(
        of: find.byKey(const ValueKey('first')),
        matching: find.byTooltip('Notification actions'),
      );
      await tester.ensureVisible(menu);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark as unread'));
      await tester.pumpAndSettle();
      expect(container.read(unreadNotificationsCountProvider), 1);
      await container.refresh(notificationsListProvider.future);
      await tester.pumpAndSettle();
      expect(container.read(unreadNotificationsCountProvider), 1);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete notification'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Cell membranes'), findsOneWidget);
      await tester.tap(menu);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete notification'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Cell membranes'), findsNothing);
      expect(container.read(unreadNotificationsCountProvider), 0);
    },
  );
}

class _InboxRepository implements NotificationsRepository {
  final readIds = <String>[];
  final unreadIds = <String>{};
  final deletedIds = <String>{};
  final pending = Completer<void>();
  bool allRead = false;

  @override
  Future<List<NotificationEntity>> getNotifications() async {
    final now = DateTime.now();
    final first = NotificationEntity(
      id: 'first',
      title: 'Cell membranes',
      actionRoute: '/study-session',
      message: '',
      type: NotificationType.study,
      timestamp: DateTime(now.year, now.month, now.day),
      isRead:
          !unreadIds.contains('first') &&
          (allRead || readIds.contains('first')),
    );
    return [
      first,
      first,
      NotificationEntity(
        id: 'second',
        title: 'Earlier notes',
        message: '',
        type: NotificationType.study,
        timestamp: now.subtract(const Duration(days: 2)),
        isRead: allRead,
      ),
      NotificationEntity(
        id: 'task',
        title: 'Essay deadline',
        message: 'Task reminder',
        type: NotificationType.task,
        timestamp: now.subtract(const Duration(minutes: 2)),
        isRead: true,
      ),
      NotificationEntity(
        id: 'summary:circuits',
        title: 'Summary ready',
        message: 'Circuit analysis',
        type: NotificationType.document,
        timestamp: now,
        isRead: true,
        actionRoute: '/summary/circuits',
      ),
      NotificationEntity(
        id: 'system',
        title: 'System update',
        message: 'Preferences saved',
        type: NotificationType.system,
        timestamp: now.subtract(const Duration(minutes: 3)),
        isRead: true,
      ),
      NotificationEntity(
        id: 'future',
        title: 'Future session',
        message: '',
        type: NotificationType.study,
        timestamp: now.add(const Duration(days: 1)),
      ),
    ].where((item) => !deletedIds.contains(item.id)).toList();
  }

  @override
  Future<void> markAsUnread(String id) async => unreadIds.add(id);

  @override
  Future<void> markAsRead(String id) {
    unreadIds.remove(id);
    readIds.add(id);
    return pending.future;
  }

  @override
  Future<void> markAllAsRead() async => allRead = true;

  @override
  Future<void> deleteNotification(String id) async => deletedIds.add(id);
}
