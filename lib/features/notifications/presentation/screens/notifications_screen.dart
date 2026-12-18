import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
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
  String? _status, _mode, _document;
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(notificationsListProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notificationsAsync = ref.watch(notificationsListProvider);
    final categoryNotifications = ref.watch(filteredNotificationsProvider);
    final filteredNotifications = categoryNotifications
        .where(
          (item) =>
              (_status == null || item.studyStatus == _status) &&
              (_mode == null || item.studyMode == _mode) &&
              (_document == null || item.documentId == _document) &&
              (_date == null || DateUtils.isSameDay(_date, item.timestamp)),
        )
        .toList();
    final activeFilter = ref.watch(notificationFilterProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: unreadCount > 0
            ? 'Notifications ($unreadCount)'
            : 'Notifications',
        fallbackRouteName: RouteNames.home,
        actions: [
          if (unreadCount > 0)
            IconButton(
              icon: Icon(
                Icons.done_all_rounded,
                color: AppColors.of(context).primaryAccent,
              ),
              tooltip: 'Mark all as read',
              onPressed: () async {
                try {
                  await ref
                      .read(notificationsListProvider.notifier)
                      .markAllAsRead();
                  if (context.mounted) {
                    context.showSnackBar('All notifications marked as read.');
                  }
                } catch (_) {
                  if (context.mounted) {
                    context.showSnackBar(
                      'Could not update notification history. Try again.',
                    );
                  }
                }
              },
            ),
          IconButton(
            icon: Icon(
              Icons.settings_outlined,
              color: AppColors.of(context).textSecondary,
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
        error: (_, _) => AppErrorView(
          title: 'Couldn’t load notifications',
          message: 'Check your connection and try again.',
          onRetry: () => ref.invalidate(notificationsListProvider),
        ),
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
                    setState(() {
                      _status = null;
                      _mode = null;
                      _document = null;
                      _date = null;
                    });
                    ref.read(notificationFilterProvider.notifier).state =
                        filter;
                  },
                ),
              ),
              if (categoryNotifications.any((item) => item.studyStatus != null))
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      _filter('Status', _status, {
                        for (final item in categoryNotifications)
                          if (item.studyStatus != null)
                            item.studyStatus!: item.studyStatus!,
                      }, (value) => setState(() => _status = value)),
                      _filter('Type', _mode, {
                        for (final item in categoryNotifications)
                          if (item.studyMode != null)
                            item.studyMode!: item.studyMode!,
                      }, (value) => setState(() => _mode = value)),
                      _filter(
                        'Document',
                        _document,
                        {
                          for (final item in categoryNotifications)
                            if (item.documentId != null)
                              item.documentId!: item.title.split(' · ').first,
                        },
                        (value) => setState(() => _document = value),
                      ),
                      TextButton(
                        onPressed: () async {
                          final today = DateTime.now();
                          final selected = await showDatePicker(
                            context: context,
                            initialDate: _date ?? today,
                            firstDate: DateTime(2000),
                            lastDate: today.add(const Duration(days: 365)),
                          );
                          if (selected != null && mounted) {
                            setState(() => _date = selected);
                          }
                        },
                        child: Text(
                          _date == null
                              ? 'Date'
                              : MaterialLocalizations.of(
                                  context,
                                ).formatShortDate(_date!),
                        ),
                      ),
                      if (_status != null ||
                          _mode != null ||
                          _document != null ||
                          _date != null)
                        TextButton(
                          onPressed: () => setState(() {
                            _status = null;
                            _mode = null;
                            _document = null;
                            _date = null;
                          }),
                          child: const Text('Clear'),
                        ),
                    ],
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
                          setState(() {
                            _status = null;
                            _mode = null;
                            _document = null;
                            _date = null;
                          });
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
                            onTap: () async {
                              try {
                                await ref
                                    .read(notificationsListProvider.notifier)
                                    .markAsRead(notif.id);
                              } catch (_) {
                                if (context.mounted) {
                                  context.showSnackBar(
                                    'Could not mark this notification as read.',
                                  );
                                }
                              }
                              if (context.mounted && notif.actionRoute != null) {
                                context.go(notif.actionRoute!);
                              }
                            },
                            onDelete: () async {
                              try {
                                await ref
                                    .read(notificationsListProvider.notifier)
                                    .deleteNotification(notif.id);
                                if (context.mounted) {
                                  context.showSnackBar('Notification deleted.');
                                }
                              } catch (_) {
                                if (context.mounted) {
                                  context.showSnackBar(
                                    'Could not update notification history. Try again.',
                                  );
                                }
                              }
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

  Widget _filter(
    String label,
    String? selected,
    Map<String, String> options,
    ValueChanged<String?> onSelected,
  ) => PopupMenuButton<String>(
    tooltip: label,
    onSelected: (value) => onSelected(value.isEmpty ? null : value),
    itemBuilder: (_) => [
      const PopupMenuItem(value: '', child: Text('All')),
      for (final option in options.entries)
        PopupMenuItem(value: option.key, child: Text(option.value)),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(selected == null ? label : options[selected] ?? label),
    ),
  );
}
