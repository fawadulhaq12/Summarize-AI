part of 'tasks_screen.dart';

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({
    required this.task,
    required this.notifier,
    this.date,
    this.suggestedTitle,
  });

  final TaskModel? task;
  final TasksNotifier notifier;
  final DateTime? date;
  final String? suggestedTitle;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  final _form = GlobalKey<FormState>();
  final _errorKey = GlobalKey();
  late final String _id;
  late final TextEditingController _title;
  late final TextEditingController _notes;
  late String? _category;
  late TaskPriority _priority;
  DateTime? _date;
  TimeOfDay? _time;
  Duration? _lead;
  DateTime? _legacyReminder;
  late final Object _initialDraft;
  TaskModel? _lastAttempt;
  bool _saving = false;
  bool _confirming = false;
  bool _sheetOpen = false;
  bool _submitted = false;
  String? _error;

  bool get _editing => widget.task != null;
  Object get _draft => (
    _title.text.trim(),
    _notes.text.trim(),
    _category,
    _priority,
    _date,
    _time,
    _lead,
    _legacyReminder,
  );

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    final today = DateUtils.dateOnly(widget.notifier.now());
    final selected = widget.date ?? today;
    _id = task?.id ?? newTaskId();
    _title = TextEditingController(text: task?.title ?? widget.suggestedTitle);
    _notes = TextEditingController(text: task?.description);
    _category = _editing ? task?.assignedCategory : 'Study Goals';
    _priority = task?.priority ?? TaskPriority.medium;
    _date = _editing ? task?.localDueDay : selected;
    if (task?.dueAt case final due?) {
      _time = TimeOfDay.fromDateTime(due.toLocal());
      if (task?.reminderAt case final reminder?) {
        _lead = due.difference(reminder);
      }
    } else {
      _legacyReminder = task?.reminderAt;
    }
    _initialDraft = _draft;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _back() async {
    if (_saving || _confirming) return;
    if (_draft == _initialDraft) {
      Navigator.of(context).pop();
      return;
    }
    _confirming = true;
    try {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your unsaved changes will be lost.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (mounted && discard == true) Navigator.of(context).pop();
    } finally {
      _confirming = false;
    }
  }

  void _update(VoidCallback change) {
    setState(() {
      change();
      _error = null;
    });
  }

  void _showError(String message) {
    setState(() => _error = message);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_errorKey.currentContext case final context? when mounted) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 180),
        );
      }
    });
  }

  Future<T?> _openSetting<T>(WidgetBuilder builder) async {
    if (_saving || _sheetOpen) return null;
    _sheetOpen = true;
    FocusScope.of(context).unfocus();
    try {
      return await _showTaskSettingSheet<T>(context, builder);
    } finally {
      _sheetOpen = false;
    }
  }

  Future<void> _pickSchedule({required bool preferTime}) async {
    final previous = widget.task;
    final result = await _openSetting<(DateTime, TimeOfDay?)>(
      (_) => _TaskScheduleSheet(
        date: _date,
        time: _time,
        preferTime: preferTime,
        existingDay: previous?.localDueDay,
        now: widget.notifier.now,
        validateTime: (day, time) {
          final due = _dueAt(day: day, time: time)!;
          if (!due.isAfter(widget.notifier.now()) && due != previous?.dueAt) {
            return 'Choose a time that is still ahead.';
          }
          return null;
        },
      ),
    );
    if (!mounted || result == null) return;
    final (date, time) = result;
    _update(() {
      _date = date;
      _time = time;
      if (time == null && _lead != null) {
        _lead = null;
        _legacyReminder = null;
      }
    });
  }

  DateTime? _dueAt({DateTime? day, TimeOfDay? time}) {
    final date = day ?? _date;
    final selected = time ?? _time;
    if (date == null || selected == null) return null;
    final saved = widget.task?.dueAt;
    if (saved != null &&
        DateUtils.isSameDay(date, widget.task?.localDueDay) &&
        TimeOfDay.fromDateTime(saved.toLocal()) == selected) {
      return saved;
    }
    return _localTime(date, selected);
  }

  DateTime _localTime(DateTime date, TimeOfDay time) {
    final result = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (!DateUtils.isSameDay(date, result) ||
        TimeOfDay.fromDateTime(result) != time) {
      throw const FormatException(
        'That local time is unavailable. Choose a different time.',
      );
    }
    return result;
  }

  static String _formatLead(Duration lead, {bool compact = false}) {
    if (lead == Duration.zero) return 'At task time';
    final minutes = lead.inMinutes;
    final (count, singular, short) = minutes % 1440 == 0
        ? (lead.inDays, 'day', 'd')
        : minutes % 60 == 0
        ? (lead.inHours, 'hour', 'hr')
        : (minutes, 'minute', 'min');
    final unit = compact && singular != 'day'
        ? short
        : '$singular${count == 1 ? '' : 's'}';
    return '$count $unit before';
  }

  Future<void> _pickReminder() async {
    try {
      final due = _dueAt();
      final result = await _openSetting<({Duration? lead, DateTime? legacy})>(
        (_) => _TaskReminderSheet(
          due: due,
          lead: _lead,
          legacy: _legacyReminder,
          savedReminder: widget.task?.reminderAt,
          now: widget.notifier.now,
        ),
      );
      if (!mounted || result == null) return;
      _update(() {
        _lead = result.lead;
        _legacyReminder = result.legacy;
      });
    } on FormatException catch (error) {
      if (mounted) _showError(error.message);
    }
  }

  static Color _priorityColor(TaskPriority priority) => switch (priority) {
    TaskPriority.high => AppColors.error,
    TaskPriority.medium => const Color(0xffcc8800),
    TaskPriority.low => const Color(0xff0876a3),
    TaskPriority.none => AppColors.textTertiary,
  };

  Future<void> _pickPriority() async {
    final result = await _openSetting<TaskPriority>(
      (_) => _TaskPrioritySheet(priority: _priority),
    );
    if (mounted && result != null) _update(() => _priority = result);
  }

  Future<void> _editCategory() async {
    final value = await showDialog<String>(
      context: context,
      builder: (context) => _TaskCategoryDialog(initial: _category),
    );
    if (mounted && value != null) {
      _update(() => _category = value.isEmpty ? null : value);
    }
  }

  void _clearDate() {
    _update(() {
      _date = null;
      _time = null;
      _lead = null;
      _legacyReminder = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _submitted = true);
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    try {
      final now = widget.notifier.now();
      final date = _date;
      if (date != null &&
          date.isBefore(DateUtils.dateOnly(now)) &&
          !DateUtils.isSameDay(date, widget.task?.localDueDay)) {
        _showError('Choose today or a future date.');
        return;
      }
      final due = _dueAt();
      final legacy = _legacyReminder;
      final reminder = _lead != null
          ? due?.subtract(_lead!)
          : legacy != null &&
                date != null &&
                !DateUtils.isSameDay(date, widget.task?.localDueDay)
          ? _localTime(date, TimeOfDay.fromDateTime(legacy.toLocal()))
          : legacy;
      final notes = _notes.text.trim();
      final draft = TaskModel(
        id: _id,
        title: _title.text.trim(),
        description: notes.isEmpty ? null : notes,
        category: _category,
        priority: _priority,
        dueDate: date,
        dueAt: due,
        reminderAt: reminder,
      );
      // Retrying the same write can return a record already committed by the API.
      final payload = draft.toInput();
      final sameAttempt =
          _lastAttempt?.toInput().entries.every(
            (entry) => payload[entry.key] == entry.value,
          ) ??
          false;
      if (!sameAttempt &&
          due != null &&
          !due.isAfter(now) &&
          due != widget.task?.dueAt) {
        _showError('Choose a time that is still ahead.');
        return;
      }
      if (reminder != null && due != null && reminder.isAfter(due)) {
        _showError('Choose a reminder at or before the task time.');
        return;
      }
      if (!sameAttempt &&
          reminder != null &&
          !reminder.isAfter(now) &&
          reminder != widget.task?.reminderAt) {
        _showError(
          'That reminder time has passed. Choose a shorter reminder or select None.',
        );
        return;
      }
      _lastAttempt = draft;
      setState(() {
        _saving = true;
        _error = null;
      });
      final saved = await widget.notifier.saveTask(draft, editing: _editing);
      if (!mounted) return;
      if (saved == null) {
        _showError('Tasks are refreshing. Try saving again shortly.');
      } else {
        Navigator.of(context).pop(saved);
      }
    } on FormatException catch (error) {
      if (mounted) _showError(error.message);
    } catch (error) {
      if (mounted) _showError(taskErrorMessage(error));
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  static String _formatTaskDate(
    BuildContext context,
    DateTime? date,
    DateTime now,
  ) {
    if (date == null) return 'No date';
    final dates = MaterialLocalizations.of(context);
    final today = DateUtils.dateOnly(now);
    final tomorrow = DateUtils.addDaysToDate(today, 1);
    final showYear = date.year != today.year;
    final short = dates.formatShortMonthDay(date);
    final formatted = showYear
        ? dates.formatCompactDate(date)
        : Localizations.localeOf(context).languageCode == 'en'
        ? '${dates.formatDecimal(date.day)} ${short.split(' ').first}'
        : short;
    if (DateUtils.isSameDay(date, today)) return 'Today, $formatted';
    if (DateUtils.isSameDay(date, tomorrow)) return 'Tomorrow, $formatted';
    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final colors = Theme.of(context).colorScheme;
    return PopScope<TaskModel>(
      canPop: !_saving && _initialDraft == _draft,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        appBar: AppTransparentAppBar(
          title: _editing ? 'Edit Task' : 'Add Task',
          titleTextStyle: type.titleLarge!.copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
          onBackPressed: _back,
          actions: [
            if (_editing)
              PopupMenuButton<String>(
                tooltip: 'More task settings',
                enabled: !_saving,
                onSelected: (value) =>
                    value == 'category' ? _editCategory() : _clearDate(),
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'category',
                    child: Text('Edit category'),
                  ),
                  if (_date != null)
                    const PopupMenuItem(
                      value: 'clear-date',
                      child: Text('Remove due date'),
                    ),
                ],
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Form(
                          key: _form,
                          autovalidateMode: _submitted
                              ? AutovalidateMode.onUserInteraction
                              : AutovalidateMode.disabled,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: SvgPicture.asset(
                                  'assets/images/task_editor.svg',
                                  width: 154,
                                  height: 118,
                                  excludeFromSemantics: true,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Text('Task title', style: type.titleMedium),
                              const SizedBox(height: 10),
                              Semantics(
                                label: 'Task title',
                                child: TextFormField(
                                  controller: _title,
                                  enabled: !_saving,
                                  textInputAction: TextInputAction.next,
                                  onChanged: (_) => setState(() {}),
                                  decoration: _fieldDecoration(
                                    colors,
                                    'Enter a title',
                                  ),
                                  validator: (value) {
                                    final title = value?.trim() ?? '';
                                    if (title.isEmpty) {
                                      return 'Enter a task title.';
                                    }
                                    if (title.runes.length > 250) {
                                      return 'Use 250 characters or fewer.';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text.rich(
                                TextSpan(
                                  text: 'Notes ',
                                  children: [
                                    TextSpan(
                                      text: '(optional)',
                                      style: type.bodyMedium,
                                    ),
                                  ],
                                ),
                                style: type.titleMedium,
                              ),
                              const SizedBox(height: 10),
                              Semantics(
                                label: 'Notes (optional)',
                                child: TextFormField(
                                  controller: _notes,
                                  enabled: !_saving,
                                  minLines: 3,
                                  maxLines: 6,
                                  onChanged: (_) => setState(() {}),
                                  decoration: _fieldDecoration(
                                    colors,
                                    'Add a note',
                                  ),
                                  validator: (value) =>
                                      (value?.trim().runes.length ?? 0) > 4000
                                      ? 'Use 4,000 characters or fewer.'
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 22),
                              AppCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: const [],
                                child: Column(
                                  children: [
                                    _TaskSettingRow(
                                      label: 'Date',
                                      value: _formatTaskDate(
                                        context,
                                        _date,
                                        widget.notifier.now(),
                                      ),
                                      icon: Icons.calendar_month_outlined,
                                      tint: _TaskSettingRow.dateTint,
                                      onTap: _saving
                                          ? null
                                          : () => _pickSchedule(
                                              preferTime: false,
                                            ),
                                    ),
                                    const Divider(height: 1),
                                    _TaskSettingRow(
                                      label: 'Time',
                                      value:
                                          _time?.format(context) ??
                                          'No specific time',
                                      icon: Icons.schedule_rounded,
                                      tint: _TaskSettingRow.timeTint,
                                      onTap: _saving
                                          ? null
                                          : () =>
                                                _pickSchedule(preferTime: true),
                                    ),
                                    const Divider(height: 1),
                                    _TaskSettingRow(
                                      label: 'Reminder',
                                      value: _lead != null
                                          ? _formatLead(_lead!, compact: true)
                                          : _legacyReminder != null
                                          ? TimeOfDay.fromDateTime(
                                              _legacyReminder!.toLocal(),
                                            ).format(context)
                                          : 'None',
                                      icon: Icons.notifications_none_rounded,
                                      tint: _TaskSettingRow.reminderTint,
                                      onTap: _saving ? null : _pickReminder,
                                    ),
                                    const Divider(height: 1),
                                    _TaskSettingRow(
                                      label: 'Priority',
                                      value: _priority.label,
                                      valueDot: _priorityColor(_priority),
                                      icon: Icons.outlined_flag_rounded,
                                      tint: _TaskSettingRow.priorityTint,
                                      onTap: _saving ? null : _pickPriority,
                                    ),
                                  ],
                                ),
                              ),
                              if (_error case final error?)
                                Padding(
                                  key: _errorKey,
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    error,
                                    style: type.bodySmall!.copyWith(
                                      color: colors.error,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: AppButton(
                    label: _editing ? 'Save Changes' : 'Save Task',
                    height: 48,
                    isLoading: _saving,
                    onPressed: _saving ? null : _save,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(ColorScheme colors, String hint) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: colors.surface,
      border: outline,
      enabledBorder: outline,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    );
  }
}

class _TaskSettingRow extends StatelessWidget {
  static const dateTint = Color(0xff4e6e2b);
  static const timeTint = Color(0xff155c60);
  static const reminderTint = Color(0xff675d80);
  static const priorityTint = Color(0xffac7508);

  const _TaskSettingRow({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.onTap,
    this.valueDot,
    this.showChevron = true,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final Color? valueDot;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final type = AppTypography.of(context);
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: onTap != null,
      child: ListTile(
        minTileHeight: 50,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        horizontalTitleGap: 12,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            color: tint.withValues(alpha: palette.isDark ? 0.24 : 0.11),
          ),
          child: Icon(icon, size: 22, color: palette.foreground(tint)),
        ),
        title: Row(
          children: [
            Expanded(child: Text(label, style: type.titleSmall)),
            const SizedBox(width: 4),
            Flexible(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (valueDot case final dot?) ...[
                      Icon(
                        Icons.circle,
                        size: 9,
                        color: palette.foreground(dot),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        value,
                        textAlign: TextAlign.end,
                        style: type.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        trailing: showChevron
            ? Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.onSurfaceVariant,
              )
            : null,
        onTap: onTap,
      ),
    );
  }
}

class _TaskCustomReminder extends StatefulWidget {
  const _TaskCustomReminder({
    required this.initial,
    required this.due,
    required this.now,
  });
  final Duration? initial;
  final DateTime due;
  final DateTime Function() now;

  @override
  State<_TaskCustomReminder> createState() => _TaskCustomReminderState();
}

class _TaskCustomReminderState extends State<_TaskCustomReminder> {
  final _form = GlobalKey<FormState>();
  static const _units = {1: 'Minutes', 60: 'Hours', 1440: 'Days'};
  late final TextEditingController _amount = TextEditingController(
    text: widget.initial?.inMinutes.toString(),
  );
  int _minutesPerUnit = 1;
  Duration? _value;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Custom reminder'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Amount before task time',
            ),
            validator: (text) {
              final value = int.tryParse(text?.trim() ?? '');
              if (value == null || value < 1) {
                return 'Enter a positive whole number.';
              }
              final now = widget.now();
              if (value >
                  widget.due.difference(now).inMinutes ~/ _minutesPerUnit) {
                return 'Choose a reminder that is still ahead.';
              }
              final lead = Duration(minutes: value * _minutesPerUnit);
              if (!widget.due.subtract(lead).isAfter(now)) {
                return 'Choose a reminder that is still ahead.';
              }
              _value = lead;
              return null;
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: _minutesPerUnit,
            decoration: const InputDecoration(labelText: 'Unit'),
            items: [
              for (final entry in _units.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _minutesPerUnit = value);
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, _value);
          }
        },
        child: const Text('Apply'),
      ),
    ],
  );
}

class _TaskCategoryDialog extends StatefulWidget {
  const _TaskCategoryDialog({required this.initial});
  final String? initial;

  @override
  State<_TaskCategoryDialog> createState() => _TaskCategoryDialogState();
}

class _TaskCategoryDialogState extends State<_TaskCategoryDialog> {
  late final TextEditingController _category = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _category.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit category'),
    content: TextField(
      controller: _category,
      maxLength: 100,
      decoration: const InputDecoration(labelText: 'Category (optional)'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _category.text.trim()),
        child: const Text('Apply'),
      ),
    ],
  );
}
