import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_feedback.dart' show AppFeedbackBanner;
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/entities/notification_entity.dart';
import '../providers/notifications_provider.dart';
import '../widgets/notification_filters.dart';
import '../widgets/notification_tile.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  Timer? _midnight;
  int _visibleLimit = 50;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_loadMore);
    _scheduleDateChange();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(notificationFilterProvider.notifier).state =
            NotificationFilter.all;
      }
    });
  }

  void _loadMore() {
    if (_scroll.hasClients &&
        _scroll.position.extentAfter < 250 &&
        ref.read(filteredNotificationsProvider).length > _visibleLimit) {
      setState(() => _visibleLimit += 50);
    }
  }

  void _changeFilter(NotificationFilter filter) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _visibleLimit = 50);
    ref.read(notificationFilterProvider.notifier).state = filter;
  }

  void _scheduleDateChange() {
    _midnight?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _scheduleDateChange();
    });
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _scheduleDateChange();
      ref.invalidate(notificationsListProvider);
    }
  }

  Future<void> _update(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        context.showSnackBar(
          'Couldn’t update this inbox. Please try again.',
          isError: true,
        );
      }
    }
  }

  Future<void> _open(NotificationEntity item) async {
    final notifier = ref.read(notificationsListProvider.notifier);
    if (item.isUnread) unawaited(_update(() => notifier.markAsRead(item.id)));
    if (item.actionRoute case final location?) {
      final route = Uri.tryParse(location);
      if (route != null && route.path.startsWith('/') && !route.hasAuthority) {
        try {
          await context.push(
            route.path.startsWith('/study-plans/')
                ? route
                      .replace(
                        queryParameters: {
                          ...route.queryParameters,
                          'inbox': '1',
                        },
                      )
                      .toString()
                : location,
          );
          return;
        } catch (_) {
          if (!mounted) return;
          context.showSnackBar(
            'This notification’s linked content is unavailable.',
            isError: true,
          );
        }
      }
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.title),
        content: Text(
          item.message.trim().isNotEmpty
              ? item.message
              : 'This notification’s linked content is unavailable.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(NotificationEntity item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete notification?'),
        content: const Text('Remove this notification from your inbox?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _update(
      () => ref
          .read(notificationsListProvider.notifier)
          .deleteNotification(item.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final notifications = ref.watch(notificationsListProvider);
    final categoryItems = ref.watch(filteredNotificationsProvider);
    final activeFilter = ref.watch(notificationFilterProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final now = DateTime.now();
    final groups = <String, List<NotificationEntity>>{
      'Today': [],
      'Earlier': [],
    };
    for (final item in categoryItems.take(_visibleLimit)) {
      groups[DateUtils.isSameDay(item.timestamp.toLocal(), now)
              ? 'Today'
              : 'Earlier']!
          .add(item);
    }
    final visible = groups.entries
        .where((group) => group.value.isNotEmpty)
        .toList();
    return AppScaffold(
      backgroundColor: colors.background,
      appBar: AppTransparentAppBar(
        title: 'Notifications',
        iconColor: colors.textPrimary,
        actions: [
          IconButton(
            icon: Icon(
              Icons.done_all_rounded,
              color: unreadCount > 0
                  ? colors.primaryDarkAccent
                  : colors.textTertiary,
            ),
            tooltip: 'Mark all as read',
            onPressed: unreadCount == 0
                ? null
                : () => _update(
                    ref.read(notificationsListProvider.notifier).markAllAsRead,
                  ),
          ),
        ],
      ),
      body: notifications.when(
        skipLoadingOnRefresh: true,
        skipError: true,
        loading: () => const AppLoading(message: 'Loading notifications…'),
        error: (_, _) => AppErrorView(
          title: 'Couldn’t load notifications',
          message: 'Check your connection and try again.',
          onRetry: () => ref.invalidate(notificationsListProvider),
        ),
        data: (_) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 0, 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: NotificationFilters(
                      activeFilter: activeFilter,
                      unreadCount: unreadCount,
                      onFilterChanged: _changeFilter,
                    ),
                  ),
                ),
                if (notifications.hasError && notifications.hasValue)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: AppFeedbackBanner(
                      message:
                          'Couldn’t refresh notifications. Showing your last loaded inbox.',
                      onRetry: () => ref.invalidate(notificationsListProvider),
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () async {
                      try {
                        ref.invalidate(notificationsListProvider);
                        await ref.read(notificationsListProvider.future);
                      } catch (_) {
                        // The cached inbox displays the inline recovery action.
                      }
                    },
                    child: ListView(
                      controller: _scroll,
                      key: const PageStorageKey('notification-inbox'),
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      children: [
                        if (visible.isEmpty)
                          AppEmptyState(
                            icon: Icons.notifications_none_rounded,
                            title: 'No notifications here',
                            message: activeFilter == NotificationFilter.all
                                ? 'Received notifications will appear here.'
                                : 'Try a different category or clear the filters.',
                            actionLabel: activeFilter == NotificationFilter.all
                                ? null
                                : 'Clear filters',
                            onAction: () =>
                                _changeFilter(NotificationFilter.all),
                          ),
                        for (final group in visible)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 26),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      left: 3,
                                      bottom: 12,
                                    ),
                                    child: Text(
                                      group.key,
                                      style: AppTypography.of(
                                        context,
                                      ).titleLarge,
                                    ),
                                  ),
                                ),
                                Material(
                                  color: colors.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(color: colors.border),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      for (final (index, item)
                                          in group.value.indexed) ...[
                                        if (index > 0)
                                          Divider(
                                            height: 1,
                                            color: colors.border,
                                            indent: 14,
                                            endIndent: 14,
                                          ),
                                        NotificationTile(
                                          key: ValueKey(item.id),
                                          notification: item,
                                          onTap: () => _open(item),
                                          onRead: () => _update(
                                            () => item.isUnread
                                                ? ref
                                                      .read(
                                                        notificationsListProvider
                                                            .notifier,
                                                      )
                                                      .markAsRead(item.id)
                                                : ref
                                                      .read(
                                                        notificationsListProvider
                                                            .notifier,
                                                      )
                                                      .markAsUnread(item.id),
                                          ),
                                          onDelete: () => _delete(item),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
