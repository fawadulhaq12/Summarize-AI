import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';

class AppCalendar extends StatefulWidget {
  final DateTime? selectedDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final ValueChanged<DateTime> onDateChanged;

  const AppCalendar({
    super.key,
    this.selectedDate,
    required this.firstDate,
    required this.lastDate,
    required this.onDateChanged,
  });

  @override
  State<AppCalendar> createState() => _AppCalendarState();
}

class _AppCalendarState extends State<AppCalendar> {
  late DateTime _currentMonth;

  @override
  void initState() {
    super.initState();
    final initial = widget.selectedDate ?? DateTime.now();
    _currentMonth = DateTime(initial.year, initial.month);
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
    final firstDayOfMonth = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final weekdayOfFirst = firstDayOfMonth.weekday;
    final offset = weekdayOfFirst == 7 ? 0 : weekdayOfFirst;
    
    final startDate = firstDayOfMonth.subtract(Duration(days: offset));
    
    return List.generate(42, (index) => startDate.add(Duration(days: index)));
  }

  bool _isSameDay(DateTime a, DateTime? b) {
    if (b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isSelectable(DateTime date) {
    final normalizedDate = DateTime(date.year, date.month, date.day);
    final normalizedFirst = DateTime(widget.firstDate.year, widget.firstDate.month, widget.firstDate.day);
    final normalizedLast = DateTime(widget.lastDate.year, widget.lastDate.month, widget.lastDate.day);
    return !normalizedDate.isBefore(normalizedFirst) && !normalizedDate.isAfter(normalizedLast);
  }

  @override
  Widget build(BuildContext context) {
    final days = _generateDays();
    final today = DateTime.now();
    
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: _prevMonth,
                icon: const Icon(Icons.chevron_left_rounded, color: AppColors.textPrimary),
                splashRadius: 24,
                tooltip: 'Previous month',
              ),
              Text(
                '${months[_currentMonth.month - 1]} ${_currentMonth.year}',
                style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.w700),
              ),
              IconButton(
                onPressed: _nextMonth,
                icon: const Icon(Icons.chevron_right_rounded, color: AppColors.textPrimary),
                splashRadius: 24,
                tooltip: 'Next month',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['S', 'M', 'T', 'W', 'T', 'F', 'S'].map((day) {
              return SizedBox(
                width: 32,
                child: Center(
                  child: Text(
                    day,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: AppSpacing.sm),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 42,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              final date = days[index];
              final isCurrentMonth = date.month == _currentMonth.month;
              final isSelected = _isSameDay(date, widget.selectedDate);
              final isToday = _isSameDay(date, today);
              final selectable = _isSelectable(date);
              
              Color textColor;
              if (isSelected) {
                textColor = Colors.white;
              } else if (!selectable || !isCurrentMonth) {
                textColor = AppColors.textSecondary.withValues(alpha: 0.4);
              } else if (isToday) {
                textColor = AppColors.primaryDark;
              } else {
                textColor = AppColors.textPrimary;
              }

              BoxDecoration decoration;
              if (isSelected) {
                decoration = const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                );
              } else if (isToday) {
                decoration = BoxDecoration(
                  color: AppColors.primaryLight.withValues(alpha: 0.3),
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary, width: 1.5),
                );
              } else {
                decoration = const BoxDecoration(shape: BoxShape.circle);
              }

              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: selectable ? () => widget.onDateChanged(date) : null,
                  customBorder: const CircleBorder(),
                  child: Ink(
                    decoration: decoration,
                    child: Center(
                      child: Text(
                        '${date.day}',
                        style: AppTypography.bodyMedium.copyWith(
                          color: textColor,
                          fontWeight: isSelected || isToday ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
