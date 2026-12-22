part of 'tasks_screen.dart';

class TaskDetailsScreen extends ConsumerStatefulWidget {
  const TaskDetailsScreen({super.key, required this.taskId});

  final String taskId;

  static Future<void> open(BuildContext context, String taskId) =>
      Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(builder: (_) => TaskDetailsScreen(taskId: taskId)),
      );

  @override
  ConsumerState<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

enum _TaskDetailAction { edit, complete, delete }

class _TaskDetailsScreenState extends ConsumerState<TaskDetailsScreen> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final String? _openedOwner = ref.read(tasksOwnerProvider);
  bool _working = false;

  void _message(String message, {SnackBarAction? action}) {
    final messenger = _messenger.currentState;
    messenger?.clearSnackBars();
    messenger?.showFeedback(message, tone: FeedbackTone.info, action: action);
  }

  Future<void> _toggle(bool completed) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final changed = await ref
          .read(tasksNotifierProvider.notifier)
          .setTaskCompleted(widget.taskId, completed);
      if (!mounted || !changed) return;
      ref.invalidate(notificationsListProvider);
      _message(
        completed ? 'Task completed.' : 'Task marked as pending.',
        action: completed
            ? SnackBarAction(label: 'Undo', onPressed: () => _toggle(false))
            : null,
      );
    } catch (error) {
      if (mounted) {
        _message(
          taskErrorMessage(error),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => _toggle(completed),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _edit(TaskModel task) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final notifier = ref.read(tasksNotifierProvider.notifier);
      final saved = await _openTaskForm(context, notifier, task: task);
      if (!mounted ||
          saved == null ||
          ref.read(tasksOwnerProvider) != _openedOwner) {
        return;
      }
      ref.invalidate(notificationsListProvider);
      final message = await _taskSavedMessage(ref, notifier, saved, task);
      if (mounted) _message(message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _delete(TaskModel task) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      if (!await _confirmTaskRemoval(context, task) ||
          !mounted ||
          ref.read(tasksOwnerProvider) != _openedOwner) {
        return;
      }
      if (await ref.read(tasksNotifierProvider.notifier).deleteTask(task.id) &&
          mounted) {
        ref.invalidate(notificationsListProvider);
        final navigator = Navigator.of(context);
        if (navigator.canPop()) {
          navigator.pop();
        } else {
          context.goNamed(RouteNames.tasks);
        }
      }
    } catch (error) {
      if (mounted) {
        _message(
          taskErrorMessage(error),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => _delete(task),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(tasksOwnerProvider);
    final state = ref.watch(tasksNotifierProvider);
    final task = owner == _openedOwner
        ? state.tasks.where((item) => item.id == widget.taskId).firstOrNull
        : null;
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final blocked = _working || state.busy.contains(widget.taskId);
    final toggleLabel = task?.isCompleted == true
        ? 'Reopen Task'
        : 'Mark Complete';
    final toggleIcon = task?.isCompleted == true
        ? Icons.undo_rounded
        : Icons.check_rounded;
    return ScaffoldMessenger(
      key: _messenger,
      child: Scaffold(
        appBar: AppTransparentAppBar(
          title: 'Task details',
          fallbackRouteName: RouteNames.tasks,
          titleTextStyle: type.titleLarge?.copyWith(
            fontSize: 21,
            fontWeight: FontWeight.w800,
          ),
          actions: [
            if (task != null)
              PopupMenuButton<_TaskDetailAction>(
                tooltip: 'Task options',
                enabled: !blocked,
                onSelected: (action) => switch (action) {
                  _TaskDetailAction.edit => _edit(task),
                  _TaskDetailAction.complete => _toggle(!task.isCompleted),
                  _TaskDetailAction.delete => _delete(task),
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: _TaskDetailAction.edit,
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Edit Task'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _TaskDetailAction.complete,
                    child: ListTile(
                      leading: Icon(toggleIcon),
                      title: Text(toggleLabel),
                    ),
                  ),
                  PopupMenuItem(
                    value: _TaskDetailAction.delete,
                    child: ListTile(
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        color: colors.error,
                      ),
                      title: Text(
                        'Delete Task',
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: task == null
              ? !state.hasLoaded && state.isLoading && owner == _openedOwner
                    ? const Center(child: AppLoading(message: 'Loading task…'))
                    : AppErrorView(
                        title: 'Task unavailable',
                        message: owner == _openedOwner && state.error != null
                            ? state.error!
                            : 'This task is no longer available.',
                        onRetry: owner == _openedOwner && state.error != null
                            ? ref.read(tasksNotifierProvider.notifier).loadTasks
                            : null,
                      )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: _TaskDetailBody(task: task, now: state.now),
                    ),
                  ),
                ),
        ),
        bottomNavigationBar: task == null
            ? null
            : SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Align(
                    alignment: Alignment.center,
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppButton(
                            label: toggleLabel,
                            icon: toggleIcon,
                            height: 48,
                            wrapLabel: true,
                            onPressed: blocked
                                ? null
                                : () => _toggle(!task.isCompleted),
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: blocked ? null : () => _edit(task),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit Task'),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              foregroundColor: colors.primaryDarkAccent,
                              textStyle: type.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _TaskDetailBody extends StatelessWidget {
  const _TaskDetailBody({required this.task, required this.now});
  final TaskModel task;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final colors = AppColors.of(context);
    final overdue = task.isOverdueAt(now);
    final status = task.isCompleted
        ? 'Completed'
        : overdue
        ? 'Overdue'
        : 'Pending';
    final statusColor = overdue
        ? colors.error
        : task.isCompleted
        ? colors.success
        : colors.warning;
    final notes = task.description;
    final due = task.dueAt;
    final reminder = task.reminderAt;
    final reminderValue = reminder == null
        ? 'None'
        : due == null ||
              reminder.isAfter(due) ||
              due.difference(reminder).inSeconds % 60 != 0
        ? TimeOfDay.fromDateTime(reminder.toLocal()).format(context)
        : _TaskEditorState._formatLead(due.difference(reminder), compact: true);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SvgPicture.asset(
            'assets/images/task_details.svg',
            width: 202,
            height: 112,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          task.title,
          style: type.headlineLarge?.copyWith(
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: overdue
                  ? colors.errorLight
                  : task.isCompleted
                  ? colors.successLight
                  : colors.warningLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    task.isCompleted
                        ? Icons.check_circle_outline
                        : overdue
                        ? Icons.error_outline
                        : Icons.circle_outlined,
                    size: 16,
                    color: statusColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    status,
                    style: type.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        if (notes != null && notes.trim().isNotEmpty) ...[
          Text('Notes', style: type.titleMedium),
          const SizedBox(height: 6),
          Text(notes, style: type.bodyMedium),
          const SizedBox(height: 24),
        ],
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [],
          child: Column(
            children: [
              _TaskSettingRow(
                label: 'Date',
                value: _TaskEditorState._formatTaskDate(
                  context,
                  task.localDueDay,
                  now,
                ),
                icon: Icons.calendar_month_outlined,
                tint: _TaskSettingRow.dateTint,
                onTap: null,
                showChevron: false,
              ),
              const Divider(height: 1),
              _TaskSettingRow(
                label: 'Time',
                value: due == null
                    ? 'No specific time'
                    : TimeOfDay.fromDateTime(due.toLocal()).format(context),
                icon: Icons.schedule_rounded,
                tint: _TaskSettingRow.timeTint,
                onTap: null,
                showChevron: false,
              ),
              const Divider(height: 1),
              _TaskSettingRow(
                label: 'Reminder',
                value: reminderValue,
                icon: Icons.notifications_none_rounded,
                tint: _TaskSettingRow.reminderTint,
                onTap: null,
                showChevron: false,
              ),
              const Divider(height: 1),
              _TaskSettingRow(
                label: 'Priority',
                value: task.priority.label,
                valueDot: _TaskEditorState._priorityColor(task.priority),
                icon: Icons.outlined_flag_rounded,
                tint: _TaskSettingRow.priorityTint,
                onTap: null,
                showChevron: false,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<TaskModel?> _openTaskForm(
  BuildContext context,
  TasksNotifier notifier, {
  TaskModel? task,
  DateTime? date,
  String? suggestedTitle,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<TaskModel>(
    builder: (_) => ScaffoldMessenger(
      child: _TaskEditor(
        task: task,
        notifier: notifier,
        date: date,
        suggestedTitle: suggestedTitle,
      ),
    ),
  ),
);

Future<String> _taskSavedMessage(
  WidgetRef ref,
  TasksNotifier notifier,
  TaskModel saved,
  TaskModel? previous,
) async {
  final message = previous == null ? 'Task created.' : 'Task updated.';
  final reminder = saved.reminderAt;
  if (reminder == null ||
      reminder == previous?.reminderAt ||
      saved.isCompleted ||
      !reminder.isAfter(notifier.now())) {
    return message;
  }
  if (!ref.read(notificationPreferenceProvider)) {
    return '$message Reminders are off in Settings.';
  }
  if (studyPushSupported) {
    try {
      final owner = ref.read(tasksOwnerProvider);
      if (owner != null) {
        await enableStudyPush(ref.read(dioClientProvider).dio, owner);
      }
      return message;
    } catch (_) {
      return '$message Enable Chrome notifications in Settings to receive reminders.';
    }
  }
  if (!TaskReminders.supported) {
    return '$message System reminders are unavailable on this platform.';
  }
  return await TaskReminders.requestPermission()
      ? message
      : '$message Allow notifications in Android settings to receive reminders.';
}

Future<bool> _confirmTaskRemoval(BuildContext context, TaskModel task) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: false,
      barrierColor: Colors.black38,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        final type = AppTypography.of(context);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.of(context).errorLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: colors.error,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Delete task?',
                  textAlign: TextAlign.center,
                  style: type.headlineLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  'This will remove “${task.title}” and its reminder.',
                  textAlign: TextAlign.center,
                  style: type.bodyMedium,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.error,
                    foregroundColor: colors.onError,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    textStyle: type.titleMedium,
                  ),
                  child: const Text('Delete Task'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: colors.onSurfaceVariant,
                    textStyle: type.titleMedium,
                  ),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ) ??
    false;
