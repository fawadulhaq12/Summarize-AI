part of 'tasks_screen.dart';

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({required this.task, required this.notifier});

  final TaskModel? task;
  final TasksNotifier notifier;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  final _form = GlobalKey<FormState>();
  late final String _id;
  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _category;
  late TaskPriority _priority;
  DateTime? _date;
  TimeOfDay? _dueTime;
  TimeOfDay? _reminder;
  DateTime? _submittedReminder;
  bool _saving = false;
  bool _submitted = false;
  String? _error;

  bool get _editing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _id = task?.id ?? newTaskId();
    _title = TextEditingController(text: task?.title);
    _description = TextEditingController(text: task?.description);
    _category = TextEditingController(
      text: _editing ? task?.assignedCategory : 'Study Goals',
    );
    _priority = task?.priority ?? TaskPriority.medium;
    _date = _editing
        ? task?.localDueDay
        : DateUtils.dateOnly(widget.notifier.now());
    final dueAt = task?.dueAt?.toLocal();
    _dueTime = dueAt == null ? null : TimeOfDay.fromDateTime(dueAt);
    _reminder = task?.reminderTime;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _category.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(widget.notifier.now());
    final selected = _date ?? today;
    final first = DateTime(today.year, today.month, today.day - 30);
    final last = DateTime(today.year, today.month, today.day + 365);
    final result = await showDatePicker(
      context: context,
      initialDate: selected,
      currentDate: today,
      firstDate: selected.isBefore(first) ? selected : first,
      lastDate: selected.isAfter(last) ? selected : last,
    );
    if (mounted && result != null) setState(() => _date = result);
  }

  Future<void> _pickTime({required bool reminder}) async {
    if (_date == null || _saving) return;
    final result = await showTimePicker(
      context: context,
      initialTime:
          (reminder ? _reminder : _dueTime) ??
          const TimeOfDay(hour: 12, minute: 0),
      builder: (context, picker) {
        final media = MediaQuery.of(context);
        // Let the picker keep its minimum height and scroll above the keyboard.
        // Otherwise Flutter's input mode can get a max height below its minimum.
        return Padding(
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: LayoutBuilder(
            builder: (_, viewport) => SingleChildScrollView(
              primary: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: viewport.maxHeight),
                child: MediaQuery(
                  data: media.removeViewInsets(removeBottom: true),
                  child: picker!,
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!mounted || result == null) return;
    setState(() {
      if (reminder) {
        _reminder = result;
      } else {
        _dueTime = result;
      }
    });
  }

  DateTime? _timestamp(TimeOfDay? time, DateTime? saved) {
    final date = _date;
    if (date == null || time == null) return null;
    final local = saved?.toLocal();
    if (local != null &&
        DateUtils.isSameDay(date, widget.task?.localDueDay) &&
        TimeOfDay.fromDateTime(local) == time) {
      return saved;
    }
    final result = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (TimeOfDay.fromDateTime(result) != time) {
      throw const FormatException(
        'That local time is unavailable. Choose a different time.',
      );
    }
    return result;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _submitted = true);
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final due = _timestamp(_dueTime, widget.task?.dueAt);
      final reminder = _timestamp(_reminder, widget.task?.reminderAt);
      if (reminder != null &&
          ((!reminder.isAfter(widget.notifier.now()) &&
                  reminder != widget.task?.reminderAt &&
                  reminder != _submittedReminder) ||
              (due != null && reminder.isAfter(due)))) {
        setState(
          () => _error = due != null && reminder.isAfter(due)
              ? 'Choose a reminder at or before the deadline.'
              : 'Choose a future reminder or remove it.',
        );
        return;
      }
      _submittedReminder = reminder;
      final saved = await widget.notifier.saveTask(
        TaskModel(
          id: _id,
          title: _title.text.trim(),
          description: _optional(_description.text),
          category: _optional(_category.text),
          priority: _priority,
          dueDate: _date,
          dueAt: due,
          reminderAt: reminder,
        ),
        editing: _editing,
      );
      if (!mounted) return;
      if (saved == null) {
        setState(
          () => _error =
              'Tasks have changed. Wait for the refresh or reopen this form and try again.',
        );
      } else {
        Navigator.of(context).pop(saved);
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = taskErrorMessage(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String? _optional(String value) =>
      value.trim().isEmpty ? null : value.trim();

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final localizations = MaterialLocalizations.of(context);
    return PopScope(
      canPop: !_saving,
      child: Padding(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            autovalidateMode: _submitted
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _editing ? 'Edit Task' : 'Create New Task',
                        style: AppTypography.of(
                          context,
                        ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _title,
                  enabled: !_saving,
                  validator: (value) {
                    final title = value?.trim() ?? '';
                    if (title.isEmpty) return 'Enter a task title.';
                    if (title.runes.length > 250) {
                      return 'Use 250 characters or fewer.';
                    }
                    return null;
                  },
                  decoration: const InputDecoration(
                    labelText: 'Task Title',
                    hintText: 'e.g. Complete chapter review',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _description,
                  enabled: !_saving,
                  maxLines: 2,
                  validator: (value) => (value?.trim().runes.length ?? 0) > 4000
                      ? 'Use 4,000 characters or fewer.'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Description (Optional)',
                    hintText: 'Add details or context',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _category,
                  enabled: !_saving,
                  validator: (value) => (value?.trim().runes.length ?? 0) > 100
                      ? 'Use 100 characters or fewer.'
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    hintText: 'e.g. Biology, AI & ML, Exam Prep',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Priority Level',
                  style: AppTypography.of(
                    context,
                  ).labelLarge!.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final priority in TaskPriority.values)
                      ChoiceChip(
                        label: Text(priority.label),
                        selected: priority == _priority,
                        onSelected: _saving
                            ? null
                            : (_) => setState(() => _priority = priority),
                        selectedColor: priority.color.withValues(alpha: 0.2),
                        labelStyle: TextStyle(
                          color: priority == _priority
                              ? AppColors.of(context).foreground(priority.color)
                              : AppColors.of(context).textPrimary,
                          fontWeight: priority == _priority
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving ? null : _pickDate,
                        icon: const Icon(Icons.event_rounded, size: 18),
                        label: Text(
                          date == null
                              ? 'Set Due Date'
                              : 'Due: ${localizations.formatCompactDate(date)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _saving || date == null
                            ? null
                            : () => _pickTime(reminder: true),
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          size: 18,
                        ),
                        label: Text(
                          _reminder == null
                              ? 'Add Reminder'
                              : 'Reminder: ${_reminder!.format(context)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    if (date != null)
                      PopupMenuButton<String>(
                        tooltip: 'Date and reminder options',
                        enabled: !_saving,
                        onSelected: (action) {
                          if (action == 'dueTime') {
                            _pickTime(reminder: false);
                            return;
                          }
                          setState(() {
                            if (action == 'clearReminder' ||
                                action == 'clearDate') {
                              _reminder = null;
                            }
                            if (action == 'clearDueTime' ||
                                action == 'clearDate') {
                              _dueTime = null;
                            }
                            if (action == 'clearDate') _date = null;
                          });
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'dueTime',
                            child: Text(
                              _dueTime == null
                                  ? 'Set due time'
                                  : 'Change due time',
                            ),
                          ),
                          if (_dueTime != null)
                            const PopupMenuItem(
                              value: 'clearDueTime',
                              child: Text('Remove due time'),
                            ),
                          if (_reminder != null)
                            const PopupMenuItem(
                              value: 'clearReminder',
                              child: Text('Remove reminder'),
                            ),
                          const PopupMenuItem(
                            value: 'clearDate',
                            child: Text('Remove due date'),
                          ),
                        ],
                      ),
                  ],
                ),
                if (_dueTime case final time?)
                  Text(
                    'Due time: ${time.format(context)}',
                    style: AppTypography.of(context).bodySmall!,
                  ),
                if (_error case final error?) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    error,
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                AppButton(
                  label: _editing ? 'Save Changes' : 'Create Task',
                  icon: Icons.check_circle_outline_rounded,
                  isLoading: _saving,
                  onPressed: _saving ? null : _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
