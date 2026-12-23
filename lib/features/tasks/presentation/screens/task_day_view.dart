part of 'tasks_screen.dart';

class _TaskWeekCalendar extends StatelessWidget {
  const _TaskWeekCalendar({
    required this.day,
    required this.today,
    required this.onSelect,
    this.onOpenMonth,
    this.compact = false,
  });

  final DateTime day;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback? onOpenMonth;
  final bool compact;

  DateTime _relativeDay(int offset) =>
      DateTime(day.year, day.month, day.day + offset);

  @override
  Widget build(BuildContext context) {
    final dates = MaterialLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final type = AppTypography.of(context);
    var dragDistance = 0.0;
    final label = DateUtils.isSameDay(day, today)
        ? 'Today'
        : DateUtils.isSameDay(day, DateUtils.addDaysToDate(today, -1))
        ? 'Yesterday'
        : DateUtils.isSameDay(day, DateUtils.addDaysToDate(today, 1))
        ? 'Tomorrow'
        : dates.formatShortMonthDay(day);
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact) ...[
          Text(label, style: type.headlineLarge),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Tooltip(
              message: 'Open calendar',
              child: InkWell(
                onTap: onOpenMonth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    dates.formatMonthYear(day),
                    style: type.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ] else
          Row(
            children: [
              Expanded(child: Text(label, style: type.headlineLarge)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  dates.formatMonthYear(day),
                  textAlign: TextAlign.end,
                  style: type.bodyMedium!.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        Semantics(
          customSemanticsActions: {
            const CustomSemanticsAction(label: 'Previous week'): () =>
                onSelect(_relativeDay(-7)),
            const CustomSemanticsAction(label: 'Next week'): () =>
                onSelect(_relativeDay(7)),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => dragDistance = 0,
            onHorizontalDragUpdate: (details) =>
                dragDistance += details.primaryDelta ?? 0,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              final motion = dragDistance.abs() >= 38 ? dragDistance : velocity;
              if (motion.abs() >= 38) {
                final rtl = Directionality.of(context) == TextDirection.rtl;
                onSelect(_relativeDay((motion < 0) != rtl ? 7 : -7));
              }
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < weekdays.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: _dateCell(
                        context,
                        dates,
                        _relativeDay(i + 1 - day.weekday),
                        weekdays[i],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _dateCell(
    BuildContext context,
    MaterialLocalizations dates,
    DateTime date,
    String weekday,
  ) {
    final colors = Theme.of(context).colorScheme;
    final type = AppTypography.of(context);
    final selected = DateUtils.isSameDay(date, day);
    final foreground = selected ? colors.onPrimary : colors.onSurface;
    final radius = BorderRadius.circular(9);
    final dateButton = Semantics(
      label: dates.formatFullDate(date),
      selected: selected,
      button: true,
      child: Material(
        color: selected
            ? colors.primary
            : compact
            ? colors.surface
            : Colors.transparent,
        borderRadius: compact && !selected ? null : radius,
        shape: compact && !selected
            ? RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: colors.outlineVariant),
              )
            : null,
        child: InkWell(
          borderRadius: radius,
          onTap: () => onSelect(date),
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 44 : 51),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!compact)
                      Text(
                        weekday,
                        style: type.labelSmall!.copyWith(color: foreground),
                      ),
                    Text(
                      dates.formatDecimal(date.day),
                      style: type.titleMedium!.copyWith(color: foreground),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!compact) return dateButton;
    return Column(
      children: [
        ExcludeSemantics(child: Text(weekday, style: type.labelSmall)),
        const SizedBox(height: 4),
        SizedBox(width: double.infinity, child: dateButton),
      ],
    );
  }
}

class _TaskFilters extends StatelessWidget {
  const _TaskFilters({required this.selected, required this.onSelected});
  final String selected;
  final ValueChanged<String> onSelected;
  static const _filters = ['All', 'Pending', 'Completed'];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(3),
      boxShadow: const [],
      borderRadius: BorderRadius.circular(11),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, filter) in _filters.indexed) ...[
              if (index > 0)
                VerticalDivider(
                  width: 1,
                  indent: 3,
                  endIndent: 3,
                  color: selected == filter || selected == _filters[index - 1]
                      ? Colors.transparent
                      : colors.outlineVariant,
                ),
              Expanded(
                child: Semantics(
                  selected: selected == filter,
                  child: TextButton(
                    onPressed: () => onSelected(filter),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 6,
                      ),
                      backgroundColor: selected == filter
                          ? colors.primary
                          : null,
                      foregroundColor: selected == filter
                          ? colors.onPrimary
                          : colors.onSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(filter, textAlign: TextAlign.center),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TaskEmptyState extends StatelessWidget {
  const _TaskEmptyState({required this.isToday, required this.filter});
  final bool isToday;
  final String filter;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Center(
          child: SvgPicture.asset(
            'assets/images/tasks_empty.svg',
            width: 154,
            height: 120,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          switch (filter) {
            'Pending' => 'No pending tasks.',
            'Completed' => 'No completed tasks yet.',
            _ => isToday ? 'No tasks for today' : 'No tasks for this day',
          },
          textAlign: TextAlign.center,
          style: type.headlineMedium!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Add a task or start with a suggestion.',
          textAlign: TextAlign.center,
          style: type.bodyMedium,
        ),
      ],
    );
  }
}

class _TaskQuickAdd extends StatelessWidget {
  const _TaskQuickAdd({required this.onSelect});
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    const suggestions = [
      ('Review lecture notes', Icons.menu_book_outlined, Color(0xff0876a3)),
      ('Work on an assignment', Icons.edit_outlined, Color(0xff9a640c)),
      ('Prepare for a quiz', Icons.help_outline_rounded, Color(0xff117a79)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Quick add', style: type.titleLarge),
        const SizedBox(height: 10),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 7),
          boxShadow: const [],
          borderRadius: BorderRadius.circular(11),
          child: Column(
            children: [
              for (final (index, (title, icon, color))
                  in suggestions.indexed) ...[
                if (index > 0) Divider(height: 1, color: colors.border),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 9),
                  minTileHeight: 46,
                  horizontalTitleGap: 12,
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: color.withValues(
                        alpha: colors.isDark ? 0.22 : 0.12,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      color: colors.foreground(color),
                      size: 21,
                    ),
                  ),
                  title: Text(title, style: type.titleSmall),
                  trailing: Icon(
                    Icons.add_rounded,
                    color: colors.primaryAccent,
                  ),
                  onTap: onSelect == null ? null : () => onSelect!(title),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TaskDayProgress extends StatelessWidget {
  const _TaskDayProgress({
    required this.completed,
    required this.total,
    required this.compact,
  });
  final int completed;
  final int total;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final colors = AppColors.of(context);
    final progress = total == 0 ? 0.0 : completed / total;
    final count = '$completed of $total completed';
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact)
          Text(count, style: type.titleLarge)
        else
          Row(
            children: [
              Expanded(child: Text('Daily progress', style: type.titleLarge)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  count,
                  textAlign: TextAlign.end,
                  style: type.bodyMedium,
                ),
              ),
            ],
          ),
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          tween: Tween(end: progress),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) => LinearProgressIndicator(
            value: value,
            minHeight: compact ? 16 : 12,
            borderRadius: BorderRadius.circular(8),
            backgroundColor: colors.primaryLight,
            color: colors.primaryAccent,
            semanticsLabel: 'Daily progress',
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: compact
          ? AppCard(
              padding: const EdgeInsets.all(14),
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [],
              child: content,
            )
          : content,
    );
  }
}

class _TaskGroup extends StatelessWidget {
  const _TaskGroup({
    required this.label,
    required this.tasks,
    required this.empty,
    required this.rowBuilder,
    this.showHeading = true,
  });

  final String label;
  final List<TaskModel> tasks;
  final String empty;
  final Widget Function(TaskModel) rowBuilder;
  final bool showHeading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = AppTypography.of(context);
    if (tasks.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            empty,
            style: type.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        if (showHeading)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 12),
              child: Text(label, style: type.titleLarge),
            ),
          ),
        DecoratedSliver(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(12),
          ),
          sliver: SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            sliver: SliverList.builder(
              itemCount: tasks.length,
              itemBuilder: (context, index) => Column(
                children: [
                  if (index > 0) const Divider(height: 1),
                  rowBuilder(tasks[index]),
                ],
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    super.key,
    required this.task,
    required this.showReminder,
    required this.onOpen,
    required this.onToggle,
    this.inlineTime = false,
  });

  final TaskModel task;
  final bool showReminder;
  final VoidCallback onOpen;
  final ValueChanged<bool>? onToggle;
  final bool inlineTime;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final type = AppTypography.of(context);
    final completed = task.isCompleted;
    final due = task.dueAt;
    final time = due == null
        ? 'No scheduled time'
        : TimeOfDay.fromDateTime(due.toLocal()).format(context);
    return Row(
      children: [
        SizedBox.square(
          dimension: 48,
          child: Center(
            child: Semantics(
              label: completed
                  ? 'Reopen ${task.title}'
                  : 'Complete ${task.title}',
              child: Checkbox(
                value: completed,
                shape: const CircleBorder(),
                side: BorderSide(color: colors.onSurfaceVariant, width: 1.6),
                activeColor: colors.primary,
                onChanged: onToggle == null
                    ? null
                    : (value) => onToggle!(value == true),
              ),
            ),
          ),
        ),
        Expanded(
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onOpen,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: inlineTime ? 48 : 58),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(1, 8, 5, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              task.title,
                              style: type.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: completed
                                    ? colors.onSurfaceVariant
                                    : colors.onSurface,
                                decoration: completed
                                    ? TextDecoration.lineThrough
                                    : null,
                                decorationColor: colors.onSurfaceVariant,
                              ),
                            ),
                            if (!inlineTime) const SizedBox(height: 3),
                            if (!inlineTime)
                              Wrap(
                                spacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    time,
                                    style: type.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  if (showReminder)
                                    Icon(
                                      Icons.notifications_none_rounded,
                                      size: 16,
                                      color: colors.onSurfaceVariant,
                                      semanticLabel: 'Reminder enabled',
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (inlineTime) ...[
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 90),
                          child: Text(
                            time,
                            textAlign: TextAlign.end,
                            style: type.bodySmall,
                          ),
                        ),
                      ],
                      if (!completed)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 21,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
