import '../../../../core/widgets/app_feedback.dart';
import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';
import '../../domain/models/task_model.dart';
import '../../domain/services/task_reminders.dart';
import '../providers/tasks_provider.dart';
import '../../../study_plan/domain/services/study_push.dart';
import '../../../../shared/providers/core_providers.dart';

part 'task_editor.dart';
part 'task_day_view.dart';
part 'task_details.dart';
part 'task_setting_sheets.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({
    super.key,
    this.initialTaskId,
    this.completeInitialTask = false,
  });
  final String? initialTaskId;
  final bool completeInitialTask;

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen>
    with WidgetsBindingObserver {
  bool _dialogOpen = false;
  String? _openedTaskId;
  DateTime? _selectedDay;
  int _undoNotices = 0;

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
      unawaited(notifier.loadTasks());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _message(
    String message, {
    SnackBarAction? action,
    bool completion = false,
  }) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (completion) _undoNotices++;
    final notice = messenger.showFeedback(
      message,
      tone: completion ? FeedbackTone.success : FeedbackTone.info,
      action: action,
      queue: _undoNotices > (completion ? 1 : 0),
    );
    if (completion) {
      unawaited(
        notice!.closed.then((_) {
          _undoNotices--;
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
        final task = tasksState.tasks
            .where((item) => item.id == target)
            .firstOrNull;
        if (task != null) {
          if (task.localDueDay case final day?) _selectDay(day, tasksState.now);
          if (complete) {
            if (!task.isCompleted) {
              await _setTaskCompleted(notifier, task.id, true);
            }
          } else {
            _showTaskDetails(task.id);
          }
        } else {
          _message('This task is no longer available.');
        }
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

    final today = DateUtils.dateOnly(tasksState.now);
    final selectedDay = _selectedDay ?? today;
    final isToday = DateUtils.isSameDay(selectedDay, today);
    final dayTasks = tasksState.tasks.where((task) {
      final date = task.localDueDay ?? task.createdAt?.toLocal();
      return date == null ? isToday : DateUtils.isSameDay(date, selectedDay);
    }).toList();
    dayTasks.sort(_compareTaskTimes);
    final pending = dayTasks.where((task) => !task.isCompleted).toList();
    final completed = dayTasks.where((task) => task.isCompleted).toList();
    final completedTab =
        tasksState.activeFilter == 'Completed' && dayTasks.isNotEmpty;
    final showReminders = ref.watch(notificationPreferenceProvider);
    final canAdd = tasksState.hasLoaded && !tasksState.isLoading;

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Daily Tasks',
        titleTextStyle: AppTypography.of(
          context,
        ).titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w800),
        fallbackRouteName: RouteNames.home,
        actions: [
          if (!completedTab)
            IconButton(
              tooltip: 'Open calendar',
              icon: const Icon(Icons.calendar_month_outlined),
              onPressed: () => _pickCalendarDay(selectedDay, today),
            ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: tasksState.hasLoaded && !completedTab
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Align(
                alignment: Alignment.center,
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 688),
                  child: AppButton(
                    label: 'Add Task',
                    icon: Icons.add_rounded,
                    height: 46,
                    onPressed: canAdd
                        ? () => _showTaskDialog(notifier, date: selectedDay)
                        : null,
                  ),
                ),
              ),
            )
          : null,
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
              child: CustomScrollView(
                key: const PageStorageKey('daily-tasks-scroll'),
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Column(
                            children: [
                              _TaskWeekCalendar(
                                day: selectedDay,
                                today: today,
                                onSelect: (day) => _selectDay(day, today),
                                compact: completedTab,
                                onOpenMonth: () =>
                                    _pickCalendarDay(selectedDay, today),
                              ),
                              const SizedBox(height: 20),
                              _TaskFilters(
                                selected: tasksState.activeFilter,
                                onSelected: notifier.setFilter,
                              ),
                            ],
                          ),
                        ),
                        if (dayTasks.isEmpty)
                          SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const SizedBox(height: 16),
                                _TaskEmptyState(
                                  isToday: isToday,
                                  filter: tasksState.activeFilter,
                                ),
                                const SizedBox(height: 22),
                                _TaskQuickAdd(
                                  onSelect: canAdd
                                      ? (title) => _showTaskDialog(
                                          notifier,
                                          date: selectedDay,
                                          suggestedTitle: title,
                                        )
                                      : null,
                                ),
                              ],
                            ),
                          )
                        else ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: _TaskDayProgress(
                                completed: completed.length,
                                total: dayTasks.length,
                                compact: completedTab,
                              ),
                            ),
                          ),
                          for (final (label, items, empty) in [
                            if (tasksState.activeFilter != 'Completed')
                              ('Pending', pending, 'No pending tasks.'),
                            if (tasksState.activeFilter != 'Pending')
                              (
                                'Completed',
                                completed,
                                'No completed tasks yet.',
                              ),
                          ])
                            if (items.isNotEmpty ||
                                tasksState.activeFilter == label)
                              _TaskGroup(
                                label: label,
                                tasks: items,
                                empty: empty,
                                showHeading: !completedTab,
                                rowBuilder: (task) => _TaskRow(
                                  key: ValueKey(task.id),
                                  task: task,
                                  inlineTime: completedTab,
                                  showReminder:
                                      showReminders &&
                                      !task.isCompleted &&
                                      task.reminderAt != null,
                                  onOpen: () => _showTaskDetails(task.id),
                                  onToggle: tasksState.busy.contains(task.id)
                                      ? null
                                      : (value) => _setTaskCompleted(
                                          notifier,
                                          task.id,
                                          value,
                                        ),
                                ),
                              ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  static int _compareTaskTimes(TaskModel first, TaskModel second) {
    final left = first.dueAt;
    final right = second.dueAt;
    final order = left == null
        ? (right == null ? 0 : 1)
        : (right == null ? -1 : left.compareTo(right));
    if (order != 0) return order;
    final firstCreated = first.createdAt;
    final secondCreated = second.createdAt;
    if (firstCreated != null && secondCreated != null) {
      final creationOrder = firstCreated.compareTo(secondCreated);
      if (creationOrder != 0) return creationOrder;
    } else if (firstCreated != secondCreated) {
      return firstCreated == null ? 1 : -1;
    }
    return first.id.compareTo(second.id);
  }

  void _selectDay(DateTime day, DateTime today) {
    setState(() => _selectedDay = DateUtils.isSameDay(day, today) ? null : day);
  }

  Future<void> _pickCalendarDay(DateTime selected, DateTime today) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final day = await showDatePicker(
        context: context,
        initialDate: selected,
        currentDate: today,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200, 12, 31),
        helpText: 'Choose a task date',
      );
      if (mounted && day != null) _selectDay(day, today);
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _setTaskCompleted(
    TasksNotifier notifier,
    String id,
    bool completed,
  ) async {
    if (!mounted) return;
    final current = ref
        .read(tasksNotifierProvider)
        .tasks
        .where((task) => task.id == id)
        .firstOrNull;
    if (current == null || current.isCompleted == completed) return;
    try {
      if (await notifier.setTaskCompleted(id, completed) && mounted) {
        ref.invalidate(notificationsListProvider);
        if (!completed) return;
        final completedAt = ref
            .read(tasksNotifierProvider)
            .tasks
            .where((task) => task.id == id)
            .firstOrNull
            ?.completedAt;
        _message(
          'Task completed.',
          completion: true,
          action: SnackBarAction(
            label: 'Undo',
            textColor: Theme.of(context).colorScheme.onPrimary,
            onPressed: () {
              if (!mounted) return;
              final task = ref
                  .read(tasksNotifierProvider)
                  .tasks
                  .where((task) => task.id == id)
                  .firstOrNull;
              if (task?.isCompleted == true &&
                  task?.completedAt == completedAt) {
                _setTaskCompleted(notifier, id, false);
              }
            },
          ),
        );
      }
    } catch (error) {
      _message(
        taskErrorMessage(error),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => _setTaskCompleted(notifier, id, completed),
        ),
      );
    }
  }

  Future<void> _showTaskDetails(String taskId) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      await TaskDetailsScreen.open(context, taskId);
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _showTaskDialog(
    TasksNotifier notifier, {
    DateTime? date,
    String? suggestedTitle,
  }) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final saved = await _openTaskForm(
        context,
        notifier,
        date: date,
        suggestedTitle: suggestedTitle,
      );
      if (!mounted || saved == null) return;
      if (saved.localDueDay case final dueDay?) {
        _selectDay(dueDay, notifier.now());
      }
      if (ref.read(tasksNotifierProvider).activeFilter ==
          (saved.isCompleted ? 'Pending' : 'Completed')) {
        notifier.setFilter('All');
      }
      ref.invalidate(notificationsListProvider);
      final message = await _taskSavedMessage(ref, notifier, saved, null);
      if (mounted) _message(message);
    } finally {
      _dialogOpen = false;
    }
  }
}
