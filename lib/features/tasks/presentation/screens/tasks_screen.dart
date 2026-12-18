import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../domain/models/task_model.dart';
import '../../domain/services/task_reminders.dart';
import '../providers/tasks_provider.dart';
import '../../../study_plan/domain/services/study_push.dart';
import '../../../../shared/providers/core_providers.dart';

part 'task_editor.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key, this.initialTaskId, this.completeInitialTask = false});
  final String? initialTaskId;
  final bool completeInitialTask;

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen>
    with WidgetsBindingObserver {
  bool _dialogOpen = false;
  String? _openedTaskId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final notifier = ref.read(tasksNotifierProvider.notifier);
      notifier.refreshClock();
      if (studyPushSupported || ref.read(tasksNotifierProvider).error != null) {
        unawaited(notifier.loadTasks());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _message(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), action: action));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tasksState = ref.watch(tasksNotifierProvider);
    final notifier = ref.read(tasksNotifierProvider.notifier);
    final target = widget.initialTaskId;
    final complete = widget.completeInitialTask;
    final taskAction = target == null ? null : '$target/$complete';
    if (taskAction == null) _openedTaskId = null;
    if (target != null && taskAction != _openedTaskId && tasksState.hasLoaded) {
      _openedTaskId = taskAction;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final task = tasksState.tasks.where((item) => item.id == target).firstOrNull;
        if (task != null) {
          if (complete) {
            if (task.isCompleted || await notifier.setTaskCompleted(task.id, true)) _message('Task completed.');
          } else { _showTaskDialog(notifier, task: task); }
        }
        else { _message('This task is no longer available.'); }
      });
    }
    ref.listen(tasksNotifierProvider.select((state) => state.error), (
      _,
      error,
    ) {
      if (error != null && ref.read(tasksNotifierProvider).hasLoaded) {
        _message(
          error,
          action: SnackBarAction(label: 'Retry', onPressed: notifier.loadTasks),
        );
      }
    });

    final filtered = tasksState.filteredTasks;
    final overdue = tasksState.overdueTasks;
    final progress = tasksState.progressRatio;
    final nextUp = tasksState.nextUp;

    Widget buildEmptyState() {
      if (tasksState.tasks.isEmpty) {
        return Center(
          child: Column(
            children: [
              Icon(
                Icons.task_alt_rounded,
                size: 52,
                color: colors.onSurfaceVariant,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'No tasks yet',
                style: AppTypography.of(
                  context,
                ).titleSmall!.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Add your first task and organize your day.',
                textAlign: TextAlign.center,
                style: AppTypography.of(
                  context,
                ).bodySmall!.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        );
      }
      if (tasksState.activeFilter == 'Pending') {
        return Center(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: Text(
              'No pending tasks.',
              style: AppTypography.of(
                context,
              ).bodyMedium!.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        );
      }
      if (tasksState.activeFilter == 'Completed') {
        return Center(
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xl),
            child: Text(
              'No completed tasks yet.',
              style: AppTypography.of(
                context,
              ).bodyMedium!.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
        );
      }
      return const SizedBox.shrink();
    }

    return AppScaffold(
      appBar: const AppTransparentAppBar(
        title: 'Daily Tasks',
        fallbackRouteName: RouteNames.home,
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'tasks_fab',
        onPressed: tasksState.hasLoaded && !tasksState.isLoading
            ? () => _showTaskDialog(notifier)
            : null,
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Task'),
        elevation: 3,
      ),
      body: tasksState.isLoading && !tasksState.hasLoaded
          ? const Center(child: AppLoading(message: 'Loading tasks...'))
          : tasksState.error != null && !tasksState.hasLoaded
          ? AppErrorView(
              title: 'Couldn’t load tasks',
              message: tasksState.error!,
              onRetry: notifier.loadTasks,
            )
          : RefreshIndicator(
              onRefresh: notifier.loadTasks,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Daily Progress Overview Card
                        AppCard(
                          backgroundColor: colors.surface,
                          borderColor: colors.outlineVariant,
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Daily Progress',
                                      style: AppTypography.of(context)
                                          .titleSmall!
                                          .copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(
                                    '${(progress * 100).round()}%',
                                    style: AppTypography.of(context)
                                        .titleMedium!
                                        .copyWith(
                                          fontWeight: FontWeight.w800,
                                          color: colors.primary,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${tasksState.completedCount} of ${tasksState.totalCount} tasks completed',
                                style: AppTypography.of(context).bodySmall!
                                    .copyWith(color: colors.onSurfaceVariant),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                  backgroundColor: colors.outlineVariant,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    colors.primary,
                                  ),
                                ),
                              ),
                              if (tasksState.totalCount > 0 &&
                                  tasksState.completedCount ==
                                      tasksState.totalCount)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.md,
                                  ),
                                  child: Text(
                                    'All tasks completed for today 🎉',
                                    style: AppTypography.of(context)
                                        .labelMedium!
                                        .copyWith(
                                          color: AppColors.strongAccent(colors),
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        // Overdue Warning Banner
                        if (overdue.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: colors.error.withValues(alpha: 0.1),
                              borderRadius: AppSpacing.roundedMd,
                              border: Border.all(
                                color: colors.error.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: colors.error,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    'You have ${overdue.length} overdue task${overdue.length > 1 ? 's' : ''}. Prioritize these first!',
                                    style: AppTypography.of(context).bodySmall!
                                        .copyWith(
                                          color: colors.error,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: AppSpacing.lg),

                        // Segmented Filter Controls
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Row(
                            children: ['All', 'Pending', 'Completed'].map((
                              filter,
                            ) {
                              final isSelected =
                                  tasksState.activeFilter == filter;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => notifier.setFilter(filter),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? colors.primary
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      filter,
                                      style: AppTypography.of(context)
                                          .labelMedium!
                                          .copyWith(
                                            color: isSelected
                                                ? colors.onPrimary
                                                : colors.onSurface,
                                            fontWeight: isSelected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),

                        const SizedBox(height: AppSpacing.lg),

                        // Next Up Feature
                        if (nextUp != null &&
                            tasksState.activeFilter != 'Completed') ...[
                          Text(
                            'Next Up',
                            style: AppTypography.of(
                              context,
                            ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          AppCard(
                            backgroundColor: colors.surface,
                            borderColor: colors.outlineVariant,
                            padding: const EdgeInsets.all(AppSpacing.md),
                            onTap:
                                tasksState.isLoading ||
                                    tasksState.busy.contains(nextUp.id)
                                ? null
                                : () => _showTaskDialog(notifier, task: nextUp),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.play_circle_fill_rounded,
                                  color: colors.primary,
                                  size: 28,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        nextUp.title,
                                        style: AppTypography.of(context)
                                            .labelLarge!
                                            .copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Wrap(
                                        spacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          if (nextUp.assignedCategory
                                              case final category?)
                                            Text(
                                              category,
                                              style: AppTypography.of(context)
                                                  .bodySmall!
                                                  .copyWith(
                                                    color:
                                                        colors.onSurfaceVariant,
                                                    fontSize: 11,
                                                  ),
                                            ),
                                          if (nextUp.dueAt != null ||
                                              nextUp.reminderAt != null)
                                            Text(
                                              TimeOfDay.fromDateTime(
                                                (nextUp.dueAt ??
                                                        nextUp.reminderAt!)
                                                    .toLocal(),
                                              ).format(context),
                                              style: AppTypography.of(context)
                                                  .bodySmall!
                                                  .copyWith(
                                                    color: colors.primary,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xl),
                        ],

                        // Tasks List or Empty State
                        if (filtered.isEmpty) ...[
                          const SizedBox(height: AppSpacing.xl),
                          buildEmptyState(),
                        ] else ...[
                          ...filtered.map((task) {
                            final blocked =
                                tasksState.isLoading ||
                                tasksState.busy.contains(task.id);
                            return _TaskCard(
                              key: ValueKey(task.id),
                              task: task,
                              isOverdue: task.isOverdueAt(tasksState.now),
                              onToggle: blocked
                                  ? null
                                  : (completed) async {
                                      try {
                                        await notifier.setTaskCompleted(
                                          task.id,
                                          completed,
                                        );
                                      } catch (error) {
                                        _message(
                                          taskErrorMessage(error),
                                          action: SnackBarAction(
                                            label: 'Retry',
                                            onPressed: () => _retryCompletion(
                                              notifier,
                                              task.id,
                                              completed,
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              onEdit: blocked
                                  ? null
                                  : () => _showTaskDialog(notifier, task: task),
                              onDelete: blocked
                                  ? null
                                  : () => _confirmDelete(notifier, task.id),
                            );
                          }),
                        ],

                        const SizedBox(height: 80), // Fab padding
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Future<void> _retryCompletion(
    TasksNotifier notifier,
    String id,
    bool completed,
  ) async {
    try {
      await notifier.setTaskCompleted(id, completed);
    } catch (error) {
      _message(taskErrorMessage(error));
    }
  }

  Future<void> _confirmDelete(TasksNotifier notifier, String taskId) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete Task?'),
          content: const Text(
            'Are you sure you want to remove this task? This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                'Delete',
                style: TextStyle(color: Theme.of(context).colorScheme.onError),
              ),
            ),
          ],
        ),
      );
      if (confirmed == true && mounted && await notifier.deleteTask(taskId)) {
        _message('Task deleted.');
      }
    } catch (error) {
      _message(
        taskErrorMessage(error),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => _confirmDelete(notifier, taskId),
        ),
      );
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _showTaskDialog(
    TasksNotifier notifier, {
    TaskModel? task,
  }) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final saved = await showModalBottomSheet<TaskModel>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => _TaskEditor(task: task, notifier: notifier),
      );
      if (!mounted || saved == null) return;
      final message = task == null ? 'Task created.' : 'Task updated.';
      if (saved.reminderAt == null ||
          saved.reminderAt == task?.reminderAt ||
          saved.isCompleted ||
          !saved.reminderAt!.isAfter(notifier.now())) {
        _message(message);
      } else if (!ref.read(notificationPreferenceProvider)) {
        _message('$message Reminders are off in Settings.');
      } else if (studyPushSupported) {
        try {
          final owner = ref.read(tasksOwnerProvider);
          if (owner == null) return;
          await enableStudyPush(ref.read(dioClientProvider).dio, owner);
          _message(message);
        } catch (_) { _message('$message Enable Chrome notifications in Settings to receive reminders.'); }
      } else if (!TaskReminders.supported) {
        _message('$message System reminders are unavailable on this platform.');
      } else {
        _message(
          await TaskReminders.requestPermission()
              ? message
              : '$message Allow notifications in Android settings to receive reminders.',
        );
      }
    } finally {
      _dialogOpen = false;
    }
  }
}

class _TaskCard extends StatelessWidget {
  final TaskModel task;
  final bool isOverdue;
  final ValueChanged<bool>? onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const _TaskCard({
    super.key,
    required this.task,
    required this.isOverdue,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        backgroundColor: colors.surface,
        borderColor: colors.outlineVariant,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Checkbox
            SizedBox(
              height: 24,
              width: 24,
              child: Checkbox(
                value: task.isCompleted,
                activeColor: AppColors.strongAccent(colors),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
                onChanged: onToggle == null
                    ? null
                    : (checked) => onToggle!(checked == true),
              ),
            ),
            const SizedBox(width: AppSpacing.md),

            // Main Task Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          task.title,
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            fontWeight: FontWeight.w600,
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                            decorationColor: colors.onSurfaceVariant,
                            color: task.isCompleted
                                ? colors.onSurfaceVariant
                                : colors.onSurface,
                          ),
                        ),
                      ),
                      // Priority Badge
                      Container(
                        margin: const EdgeInsets.only(left: AppSpacing.sm),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: task.priority.color.withValues(alpha: 0.1),
                          borderRadius: AppSpacing.roundedSm,
                        ),
                        child: Text(
                          task.priority.label,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.of(
                              context,
                            ).foreground(task.priority.color),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (task.description != null &&
                      task.description!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      task.description!,
                      style: AppTypography.of(
                        context,
                      ).bodySmall!.copyWith(color: colors.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (task.localDueDay case final date?)
                        Text(
                          'Due ${MaterialLocalizations.of(context).formatCompactDate(date)}'
                          '${task.dueAt == null ? '' : ' · ${TimeOfDay.fromDateTime(task.dueAt!.toLocal()).format(context)}'}',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            fontSize: 11,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      if (task.assignedCategory case final category?)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: AppSpacing.roundedSm,
                            border: Border.all(color: colors.outlineVariant),
                          ),
                          child: Text(
                            category,
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  fontSize: 11,
                                  color: colors.onSurfaceVariant,
                                ),
                          ),
                        ),
                      if (task.reminderTime != null) ...[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 13,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                task.reminderTime!.format(context),
                                style: AppTypography.of(context).bodySmall!
                                    .copyWith(
                                      fontSize: 11,
                                      color: colors.onSurfaceVariant,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (isOverdue) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.error.withValues(alpha: 0.1),
                            borderRadius: AppSpacing.roundedSm,
                          ),
                          child: Text(
                            'Overdue',
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  fontSize: 10,
                                  color: colors.error,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Actions Menu
            SizedBox(
              height: 24,
              child: PopupMenuButton<String>(
                enabled: onEdit != null || onDelete != null,
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
                onSelected: (val) {
                  if (val == 'edit') onEdit?.call();
                  if (val == 'delete') onDelete?.call();
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Edit'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: colors.error,
                        ),
                        SizedBox(width: 8),
                        Text('Delete', style: TextStyle(color: colors.error)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
