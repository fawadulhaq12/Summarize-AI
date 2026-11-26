import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/entities/notification_entity.dart';
import '../providers/notifications_provider.dart';
import '../widgets/notification_filters.dart';
import '../widgets/notification_tile.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsListProvider);
    final filteredNotifications = ref.watch(filteredNotificationsProvider);
    final activeFilter = ref.watch(notificationFilterProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: unreadCount > 0 ? 'Notifications ($unreadCount)' : 'Notifications',
        fallbackRouteName: RouteNames.home,
        actions: [
          if (unreadCount > 0)
            IconButton(
              icon: const Icon(
                Icons.done_all_rounded,
                color: AppColors.primary,
              ),
              tooltip: 'Mark all as read',
              onPressed: () {
                ref.read(notificationsListProvider.notifier).markAllAsRead();
                context.showSnackBar('All notifications marked as read.');
              },
            ),
          IconButton(
            icon: const Icon(
              Icons.settings_outlined,
              color: AppColors.textSecondary,
            ),
            tooltip: 'Notification Settings',
            onPressed: () {
              context.goNamed(RouteNames.settings);
            },
          ),
        ],
      ),
      body: notificationsAsync.when(
        loading: () => const AppLoading(message: 'Loading notifications...'),
        error: (err, stack) => Center(child: Text(err.toString())),
        data: (_) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Filters Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: NotificationFilters(
                  activeFilter: activeFilter,
                  onFilterChanged: (filter) {
                    ref.read(notificationFilterProvider.notifier).state =
                        filter;
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xs),

              // Notifications List or Empty State
              Expanded(
                child: filteredNotifications.isEmpty
                    ? AppEmptyState(
                        icon: Icons.notifications_off_outlined,
                        title: 'No Notifications',
                        message:
                            'You have caught up with all updates in this category.',
                        actionLabel: 'View All Notifications',
                        onAction: () {
                          ref.read(notificationFilterProvider.notifier).state =
                              NotificationFilter.all;
                        },
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: filteredNotifications.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final notif = filteredNotifications[index];
                          return NotificationTile(
                            notification: notif,
                            onTap: () {
                              ref
                                  .read(notificationsListProvider.notifier)
                                  .markAsRead(notif.id);
                              if (notif.actionRoute != null) {
                                context.go(notif.actionRoute!);
                              }
                            },
                            onDelete: () {
                              ref
                                  .read(notificationsListProvider.notifier)
                                  .deleteNotification(notif.id);
                              context.showSnackBar('Notification deleted.');
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
