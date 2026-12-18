import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';

class AppCalendar extends StatefulWidget {
  /// Start of the selected study period.
  final DateTime? startDate;

  /// End of the selected study period.
  final DateTime? endDate;

  /// Earliest selectable date.
  final DateTime firstDate;

  /// Latest selectable date.
  final DateTime lastDate;
  final DateTime? currentDate;
  final bool Function(DateTime)? selectableDay;

  /// Callback when a date range is selected (start and end dates, inclusive).
  /// [end] can be null when start is selected and end date is pending.
  final void Function(DateTime start, DateTime? end)? onRangeChanged;

  /// Legacy single date support.
  final DateTime? selectedDate;

  /// Legacy single date callback.
  final ValueChanged<DateTime>? onDateChanged;

  const AppCalendar({
    super.key,
    this.startDate,
    this.endDate,
    this.selectedDate,
    required this.firstDate,
    required this.lastDate,
    this.currentDate,
    this.selectableDay,
    this.onRangeChanged,
    this.onDateChanged,
  });

  @override
  State<AppCalendar> createState() => _AppCalendarState();
}

class _AppCalendarState extends State<AppCalendar> {
  late DateTime _currentMonth;
  DateTime? _tempStart;
  DateTime? _tempEnd;
  bool _isSelectingEnd = false;

  @override
  void initState() {
    super.initState();
    final preferred = widget.startDate ?? widget.selectedDate;
    final initial = preferred != null && _isSelectable(preferred)
        ? preferred
        : widget.firstDate;
    _currentMonth = DateTime(initial.year, initial.month);
    _tempStart = widget.startDate ?? widget.selectedDate;
    _tempEnd = widget.endDate;
    _isSelectingEnd = _tempStart != null && _tempEnd == null;
  }

  @override
  void didUpdateWidget(covariant AppCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.startDate != oldWidget.startDate ||
        widget.endDate != oldWidget.endDate ||
        widget.selectedDate != oldWidget.selectedDate) {
      _tempStart = widget.startDate ?? widget.selectedDate;
      _tempEnd = widget.endDate;
      _isSelectingEnd = _tempStart != null && _tempEnd == null;
    }
    if (_tempStart != null && !_isSelectable(_tempStart!)) {
      _tempStart = null;
      _tempEnd = null;
      _isSelectingEnd = false;
    }
  }

  void _nextMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1);
    });
  }

  void _prevMonth() {
    setState(() {
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1);
    });
  }

  List<DateTime> _generateDays() {
    final firstDayOfMonth = DateTime(
      _currentMonth.year,
      _currentMonth.month,
      1,
    );
    final weekdayOfFirst = firstDayOfMonth.weekday;
    final offset = weekdayOfFirst == 7 ? 0 : weekdayOfFirst;

    return List.generate(
      42,
      (index) =>
          DateTime(_currentMonth.year, _currentMonth.month, 1 - offset + index),
    );
  }

  bool _isSameDay(DateTime a, DateTime? b) {
    if (b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isSelectable(DateTime date) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final normalizedFirst = DateTime(
      widget.firstDate.year,
      widget.firstDate.month,
      widget.firstDate.day,
    );
    final normalizedLast = DateTime(
      widget.lastDate.year,
      widget.lastDate.month,
      widget.lastDate.day,
    );
    return !normalizedDate.isBefore(normalizedFirst) &&
        !normalizedDate.isAfter(normalizedLast) &&
        (widget.selectableDay?.call(normalizedDate) ?? true);
  }

  void _handleDateTap(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    if (!_isSelectable(normalized)) return;

    if (widget.onRangeChanged != null) {
      setState(() {
        if (!_isSelectingEnd || _tempStart == null) {
          // First tap: set start of range, wait for end date
          _tempStart = normalized;
          _tempEnd = null;
          _isSelectingEnd = true;
          widget.onRangeChanged!(normalized, null);
        } else {
          // Second tap: set end of range
          DateTime s = _tempStart!;
          DateTime e = normalized;
          if (e.isBefore(s)) {
            final swap = s;
            s = e;
            e = swap;
          }
          _tempStart = s;
          _tempEnd = e;
          _isSelectingEnd = false;
          widget.onRangeChanged!(s, e);
        }
      });
    } else if (widget.onDateChanged != null) {
      widget.onDateChanged!(normalized);
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = _generateDays();
    final today = widget.currentDate ?? DateTime.now();

    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    final effectiveStart =
        _tempStart ?? widget.startDate ?? widget.selectedDate;
    final effectiveEnd = _tempEnd ?? widget.endDate;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header with Month and Navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: _prevMonth,
                icon: Icon(
                  Icons.chevron_left_rounded,
                  color: AppColors.of(context).textPrimary,
                ),
                splashRadius: 24,
                tooltip: 'Previous month',
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${months[_currentMonth.month - 1]} ${_currentMonth.year}',
                    style: AppTypography.of(
                      context,
                    ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (_isSelectingEnd)
                    Text(
                      'Select an end date',
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).primaryAccent,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              IconButton(
                onPressed: _nextMonth,
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.of(context).textPrimary,
                ),
                splashRadius: 24,
                tooltip: 'Next month',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Weekday Labels
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['S', 'M', 'T', 'W', 'T', 'F', 'S'].map((day) {
              return SizedBox(
                width: 36,
                child: Center(
                  child: Text(
                    day,
                    style: AppTypography.of(context).bodyMedium!.copyWith(
                      color: AppColors.of(context).textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Calendar 7x6 Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 4,
              crossAxisSpacing: 0,
              childAspectRatio: 1.15,
            ),
            itemBuilder: (context, index) {
              final date = days[index];
              final col = index % 7;
              final isCurrentMonth = date.month == _currentMonth.month;
              final selectable = _isSelectable(date);
              final isToday = _isSameDay(date, today);

              final isStart =
                  selectable &&
                  effectiveStart != null &&
                  _isSameDay(date, effectiveStart);
              final isEnd =
                  selectable &&
                  effectiveEnd != null &&
                  _isSameDay(date, effectiveEnd);
              final isSingleDay = isStart && isEnd;
              final isInRange =
                  selectable &&
                  effectiveStart != null &&
                  effectiveEnd != null &&
                  date.isAfter(effectiveStart) &&
                  date.isBefore(effectiveEnd);

              Color textColor;
              if (isStart || isEnd) {
                textColor = Colors.white;
              } else if (!selectable || !isCurrentMonth) {
                textColor = AppColors.of(
                  context,
                ).textSecondary.withValues(alpha: 0.35);
              } else if (isInRange) {
                textColor = AppColors.primaryDark;
              } else if (isToday) {
                textColor = AppColors.primaryDark;
              } else {
                textColor = AppColors.of(context).textPrimary;
              }

              return Stack(
                alignment: Alignment.center,
                children: [
                  // Subtle green ribbon fill connecting dates in range
                  if (isInRange)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 4,
                      bottom: 4,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.of(
                            context,
                          ).primaryLight.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.horizontal(
                            left: col == 0
                                ? const Radius.circular(18)
                                : Radius.zero,
                            right: col == 6
                                ? const Radius.circular(18)
                                : Radius.zero,
                          ),
                        ),
                      ),
                    ),

                  // Start date right-connector (when range spans multiple days)
                  if (isStart &&
                      !isSingleDay &&
                      effectiveEnd != null &&
                      col != 6)
                    Positioned(
                      left: 18,
                      right: 0,
                      top: 4,
                      bottom: 4,
                      child: Container(
                        color: AppColors.of(
                          context,
                        ).primaryLight.withValues(alpha: 0.45),
                      ),
                    ),

                  // End date left-connector (when range spans multiple days)
                  if (isEnd &&
                      !isSingleDay &&
                      effectiveStart != null &&
                      col != 0)
                    Positioned(
                      left: 0,
                      right: 18,
                      top: 4,
                      bottom: 4,
                      child: Container(
                        color: AppColors.of(
                          context,
                        ).primaryLight.withValues(alpha: 0.45),
                      ),
                    ),

                  // The interactive day cell badge
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: selectable ? () => _handleDateTap(date) : null,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isStart
                              ? AppColors.primaryDark
                              : (isEnd
                                    ? AppColors.primary
                                    : (isToday && !isInRange
                                          ? AppColors.of(context).primaryLight
                                                .withValues(alpha: 0.3)
                                          : Colors.transparent)),
                          border: isToday && !isStart && !isEnd
                              ? Border.all(color: AppColors.primary, width: 1.5)
                              : null,
                        ),
                        child: Center(
                          child: Text(
                            '${date.day}',
                            style: AppTypography.of(context).bodyMedium!
                                .copyWith(
                                  color: textColor,
                                  fontWeight:
                                      (isStart || isEnd || isToday || isInRange)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
