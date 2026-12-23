part of 'tasks_screen.dart';

Future<T?> _showTaskSettingSheet<T>(
  BuildContext context,
  WidgetBuilder builder,
) => showModalBottomSheet<T>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  barrierColor: Colors.black38,
  backgroundColor: Theme.of(context).colorScheme.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  constraints: const BoxConstraints(maxWidth: 560),
  builder: builder,
);

class _TaskSettingSheet extends StatelessWidget {
  const _TaskSettingSheet({
    required this.title,
    required this.button,
    required this.onConfirm,
    required this.children,
    this.error,
  });

  final String title;
  final String button;
  final VoidCallback onConfirm;
  final List<Widget> children;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: SizedBox(
        height: 462,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: type.headlineLarge,
                  ),
                  const SizedBox(height: 12),
                  ...children,
                ],
              ),
            ),
            if (error case final message?)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 8),
            AppButton(
              label: button,
              height: 52,
              wrapLabel: true,
              onPressed: onConfirm,
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskScheduleSheet extends StatefulWidget {
  const _TaskScheduleSheet({
    required this.date,
    required this.time,
    required this.preferTime,
    required this.existingDay,
    required this.now,
    required this.validateTime,
  });

  final DateTime? date;
  final TimeOfDay? time;
  final bool preferTime;
  final DateTime? existingDay;
  final DateTime Function() now;
  final String? Function(DateTime, TimeOfDay) validateTime;

  @override
  State<_TaskScheduleSheet> createState() => _TaskScheduleSheetState();
}

class _TaskScheduleSheetState extends State<_TaskScheduleSheet> {
  late DateTime _date;
  late DateTime _week;
  late bool _timed;
  late int _hour;
  late int _minute;
  late int _period;
  late final FixedExtentScrollController _hours;
  late final FixedExtentScrollController _minutes;
  late final FixedExtentScrollController _periods;
  bool _monthOpen = false;
  String? _error;

  DateTime get _today => DateUtils.dateOnly(widget.now());
  DateTime get _firstDate {
    final existing = widget.existingDay;
    return existing != null && existing.isBefore(_today) ? existing : _today;
  }

  DateTime get _lastDate {
    final limit = DateTime(2200, 12, 31);
    final existing = widget.existingDay;
    return existing != null && existing.isAfter(limit) ? existing : limit;
  }

  static DateTime _startOfWeek(DateTime day) =>
      DateUtils.addDaysToDate(day, 1 - day.weekday);

  bool _canSelect(DateTime day) =>
      !day.isAfter(_lastDate) &&
      (!day.isBefore(_today) || DateUtils.isSameDay(day, widget.existingDay));

  @override
  void initState() {
    super.initState();
    final now = widget.now();
    final initial = widget.date;
    _date = initial != null && _canSelect(initial) ? initial : _today;
    _week = _startOfWeek(_date);
    final nextHour = DateTime(now.year, now.month, now.day, now.hour + 1);
    final time =
        widget.time ??
        TimeOfDay.fromDateTime(nextHour.day == now.day ? nextHour : now);
    _timed = widget.time != null || widget.preferTime;
    _hour = (time.hour + 11) % 12;
    _minute = time.minute;
    _period = time.hour ~/ 12;
    _hours = FixedExtentScrollController(initialItem: _hour);
    _minutes = FixedExtentScrollController(initialItem: _minute);
    _periods = FixedExtentScrollController(initialItem: _period);
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    _periods.dispose();
    super.dispose();
  }

  void _chooseDate(DateTime day) => setState(() {
    _date = day;
    _week = _startOfWeek(day);
    _error = null;
  });

  Future<void> _openMonth() async {
    if (_monthOpen) return;
    _monthOpen = true;
    try {
      final date = await showDatePicker(
        context: context,
        currentDate: _today,
        initialDate: _canSelect(_date) ? _date : _today,
        firstDate: _firstDate,
        lastDate: _lastDate,
        selectableDayPredicate: _canSelect,
      );
      if (mounted && date != null) _chooseDate(date);
    } finally {
      _monthOpen = false;
    }
  }

  void _confirm() {
    final time = _timed
        ? TimeOfDay(hour: (_hour + 1) % 12 + _period * 12, minute: _minute)
        : null;
    String? error;
    if (!_canSelect(_date)) {
      error = 'Choose today or a future date.';
    } else if (time != null) {
      try {
        error = widget.validateTime(_date, time);
      } on FormatException catch (exception) {
        error = exception.message;
      }
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, (_date, time));
  }

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final type = AppTypography.of(context);
    final weekEnd = DateUtils.addDaysToDate(_week, 6);
    final labelDay = !_date.isBefore(_week) && !_date.isAfter(weekEnd)
        ? _date
        : DateUtils.addDaysToDate(_week, 3);
    final weekdays = List.generate(
      7,
      (index) => DateUtils.addDaysToDate(_week, index),
    );
    return _TaskSettingSheet(
      title: 'Date & time',
      button: 'Set date & time',
      error: _error,
      onConfirm: _confirm,
      children: [
        Row(
          children: [
            const _TaskSheetIcon(
              icon: Icons.calendar_today_outlined,
              tint: _TaskSettingRow.dateTint,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Tooltip(
                message: 'Choose month and year',
                child: InkWell(
                  onTap: _openMonth,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        dates.formatMonthYear(labelDay),
                        style: type.titleMedium,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Previous week',
              onPressed: _week.isAfter(_startOfWeek(_firstDate))
                  ? () => setState(
                      () => _week = DateUtils.addDaysToDate(_week, -7),
                    )
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              tooltip: 'Next week',
              onPressed: weekEnd.isBefore(_lastDate)
                  ? () => setState(
                      () => _week = DateUtils.addDaysToDate(_week, 7),
                    )
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final day in weekdays)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _dayTile(day),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        const Divider(),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 264),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: _timed
                        ? AppColors.of(context).primaryLight
                        : colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                Row(
                  children: [
                    _wheel(
                      'Hours',
                      _hours,
                      12,
                      _hour,
                      (i) => '${i + 1}',
                      (i) => _hour = i,
                    ),
                    Text(':', style: type.titleLarge),
                    _wheel(
                      'Minutes',
                      _minutes,
                      60,
                      _minute,
                      (i) => i.toString().padLeft(2, '0'),
                      (i) => _minute = i,
                    ),
                    _wheel(
                      'AM or PM',
                      _periods,
                      2,
                      _period,
                      (i) => i == 0
                          ? dates.anteMeridiemAbbreviation
                          : dates.postMeridiemAbbreviation,
                      (i) => _period = i,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () => setState(() {
              _timed = !_timed;
              _error = null;
            }),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            child: Text(_timed ? 'No specific time' : 'Add a time'),
          ),
        ),
      ],
    );
  }

  Widget _dayTile(DateTime day) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dates = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final selected = DateUtils.isSameDay(day, _date);
    final enabled = _canSelect(day);
    final foreground = selected
        ? colors.onPrimary
        : enabled
        ? colors.onSurface
        : colors.onSurface.withValues(alpha: .42);
    final radius = BorderRadius.circular(12);
    return Semantics(
      label: dates.formatFullDate(day),
      selected: selected,
      button: true,
      enabled: enabled,
      child: Material(
        color: selected ? colors.primary : colors.surfaceContainerLow,
        borderRadius: radius,
        child: InkWell(
          onTap: enabled ? () => _chooseDate(day) : null,
          borderRadius: radius,
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    child: Text(
                      weekdays[day.weekday - 1],
                      style: TextStyle(fontSize: 12, color: foreground),
                    ),
                  ),
                  Text(
                    dates.formatDecimal(day.day),
                    style: TextStyle(
                      fontSize: 16,
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wheel(
    String label,
    FixedExtentScrollController controller,
    int count,
    int selected,
    String Function(int) text,
    ValueChanged<int> update,
  ) {
    final colors = Theme.of(context).colorScheme;
    return Expanded(
      child: Semantics(
        label: label,
        child: SizedBox(
          height: 126,
          child: CupertinoPicker(
            key: ValueKey(label),
            itemExtent: 42,
            looping: count > 2,
            scrollController: controller,
            selectionOverlay: null,
            onSelectedItemChanged: (index) => setState(() {
              update(index);
              _timed = true;
              _error = null;
            }),
            children: List.generate(
              count,
              (index) => Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text(index),
                    style: AppTypography.of(context).titleLarge?.copyWith(
                      color: _timed && index == selected
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                      fontWeight: _timed && index == selected
                          ? FontWeight.w800
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskReminderSheet extends StatefulWidget {
  const _TaskReminderSheet({
    required this.due,
    required this.lead,
    required this.legacy,
    required this.savedReminder,
    required this.now,
  });

  final DateTime? due;
  final Duration? lead;
  final DateTime? legacy;
  final DateTime? savedReminder;
  final DateTime Function() now;

  @override
  State<_TaskReminderSheet> createState() => _TaskReminderSheetState();
}

class _TaskReminderSheetState extends State<_TaskReminderSheet> {
  static const _presets = [
    Duration.zero,
    Duration(minutes: 10),
    Duration(minutes: 30),
    Duration(hours: 1),
  ];
  late Duration? _lead = widget.lead;
  late DateTime? _legacy = widget.legacy;
  late bool _custom =
      _legacy != null || (_lead != null && !_presets.contains(_lead));
  bool _customOpen = false;
  String? _error;

  bool _valid(Duration? lead) {
    if (lead == null) return true;
    final reminder = widget.due?.subtract(lead);
    return reminder != null &&
        !lead.isNegative &&
        (reminder.isAfter(widget.now()) || reminder == widget.savedReminder);
  }

  void _select(Duration? lead, {bool custom = false}) => setState(() {
    _lead = lead;
    _legacy = null;
    _custom = custom;
    _error = null;
  });

  Future<void> _openCustom() async {
    final due = widget.due;
    if (_customOpen || due == null) return;
    _customOpen = true;
    try {
      final lead = await showDialog<Duration>(
        context: context,
        builder: (_) => _TaskCustomReminder(
          initial: _custom ? _lead : null,
          due: due,
          now: widget.now,
        ),
      );
      if (mounted && lead != null) _select(lead, custom: true);
    } finally {
      _customOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) => _TaskSettingSheet(
    title: 'Reminder',
    button: 'Set reminder',
    error: _error,
    onConfirm: () {
      if (!_valid(_lead)) {
        setState(() => _error = 'Choose a reminder that is still ahead.');
        return;
      }
      Navigator.pop(context, (lead: _lead, legacy: _legacy));
    },
    children: [
      if (widget.due == null)
        const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: Text('Set a task time to enable reminders.'),
        ),
      _TaskSheetChoice(
        label: 'None',
        selected: !_custom && _lead == null,
        onTap: () => _select(null),
      ),
      for (final lead in _presets) ...[
        const Divider(height: 1),
        _TaskSheetChoice(
          label: _TaskEditorState._formatLead(lead),
          selected: !_custom && _lead == lead,
          onTap: _valid(lead) ? () => _select(lead) : null,
        ),
      ],
      const Divider(height: 1),
      _TaskSheetChoice(
        label: 'Custom',
        subtitle: !_custom
            ? null
            : _lead != null
            ? _TaskEditorState._formatLead(_lead!)
            : TimeOfDay.fromDateTime(_legacy!.toLocal()).format(context),
        selected: _custom,
        onTap: widget.due?.isAfter(widget.now()) == true ? _openCustom : null,
        showChevron: true,
      ),
      const Divider(height: 1),
    ],
  );
}

class _TaskPrioritySheet extends StatefulWidget {
  const _TaskPrioritySheet({required this.priority});
  final TaskPriority priority;

  @override
  State<_TaskPrioritySheet> createState() => _TaskPrioritySheetState();
}

class _TaskPrioritySheetState extends State<_TaskPrioritySheet> {
  late TaskPriority _priority = widget.priority;

  @override
  Widget build(BuildContext context) => _TaskSettingSheet(
    title: 'Priority',
    button: 'Set priority',
    onConfirm: () => Navigator.pop(context, _priority),
    children: [
      for (final priority in TaskPriority.values.reversed) ...[
        if (priority != TaskPriority.high) const Divider(height: 1),
        _TaskSheetChoice(
          label: priority.label,
          selected: _priority == priority,
          leading: _TaskSheetIcon(
            icon: Icons.outlined_flag_rounded,
            tint: _TaskEditorState._priorityColor(priority),
          ),
          onTap: () => setState(() => _priority = priority),
        ),
      ],
    ],
  );
}

class _TaskSheetChoice extends StatelessWidget {
  const _TaskSheetChoice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
    this.subtitle,
    this.showChevron = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? leading;
  final String? subtitle;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final indicator = Icon(
      selected
          ? Icons.check_circle_rounded
          : Icons.radio_button_unchecked_rounded,
      size: 23,
      color: selected ? colors.primary : colors.outline,
    );
    return ListTile(
      minTileHeight: leading == null ? 48 : 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      horizontalTitleGap: 12,
      minLeadingWidth: 24,
      leading: leading ?? indicator,
      trailing: leading != null
          ? indicator
          : showChevron
          ? const Icon(Icons.chevron_right_rounded)
          : null,
      title: Text(label),
      subtitle: subtitle == null ? null : Text(subtitle!),
      selected: selected,
      selectedColor: colors.onSurface,
      enabled: onTap != null,
      onTap: onTap,
    );
  }
}

class _TaskSheetIcon extends StatelessWidget {
  const _TaskSheetIcon({required this.icon, required this.tint});
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: palette.isDark ? .24 : .11),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 23, color: palette.foreground(tint)),
    );
  }
}
