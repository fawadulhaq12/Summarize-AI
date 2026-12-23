import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/study_plan_model.dart';

class StudySchedulePreview {
  const StudySchedulePreview({this.slotsByDay = const {}, this.error});

  final Map<DateTime, List<DateTime>> slotsByDay;
  final String? error;
  List<DateTime> get slots => slotsByDay.values.expand((day) => day).toList();
  int get sessionCount =>
      slotsByDay.values.fold(0, (total, day) => total + day.length);
  int get validDays => slotsByDay.values.where((day) => day.isNotEmpty).length;

  int deliveryUpperBound({required bool enabled, int? dailyLimit, int? quietStart, int? quietEnd}) {
    if (!enabled) return 0;
    return slotsByDay.values.fold(0, (total, slots) {
      final eligible = slots.where((slot) {
        if (quietStart == null || quietEnd == null) return true;
        final minute = slot.hour * 60 + slot.minute;
        final quiet = quietStart < quietEnd
            ? minute >= quietStart && minute < quietEnd
            : minute >= quietStart || minute < quietEnd;
        return !quiet;
      }).length;
      return total + (dailyLimit == null ? eligible : eligible.clamp(0, dailyLimit));
    });
  }
  List<int> get timestamps =>
      slots.map((time) => time.millisecondsSinceEpoch).toList();

  bool isPartial(StudyPlanModel plan) =>
      sessionCount < plan.totalPlanNotifications;

  bool needsConfirmation(StudyPlanModel plan) =>
      error == null &&
      isPartial(plan) &&
      !listEquals(timestamps, plan.confirmedSlots);
}

class StudyScheduleRules {
  const StudyScheduleRules(this.now, {this.resolveTimestamp});

  final DateTime now;
  final DateTime? Function(DateTime date, int minute)? resolveTimestamp;
  static const intervalOptions = [10, 15, 30, 60];
  static const int _lastMinute = 1439;
  static const _todayTooShort =
      'There isn’t enough time left today before midnight. Select tomorrow or change the time window or frequency.';
  DateTime get cutoff => now;
  DateTime get today => day(now);

  static DateTime day(DateTime value, [int offset = 0]) =>
      DateTime(value.year, value.month, value.day + offset);

  static DateTime endForDuration(DateTime start, int days) =>
      day(start, days - 1);

  DateTime? timestamp(DateTime date, int minute) {
    final resolve = resolveTimestamp;
    if (resolve != null) return resolve(date, minute);
    final stamp = DateTime(
      date.year,
      date.month,
      date.day,
      minute ~/ 60,
      minute % 60,
    );
    bool matches(DateTime value) =>
        day(value) == day(date) && value.hour * 60 + value.minute == minute;
    if (!matches(stamp)) return null;

    // Resolve a repeated wall-clock time to its first occurrence, like the API.
    final earlier = stamp.subtract(const Duration(days: 1));
    final offsetChange = earlier.timeZoneOffset - stamp.timeZoneOffset;
    final first = stamp.subtract(offsetChange);
    return offsetChange > Duration.zero && matches(first) ? first : stamp;
  }

  bool allowsDate(DateTime date) {
    final selected = day(date);
    return !selected.isBefore(today) && !selected.isAfter(day(today, 365));
  }

  String? dateError(StudyPlanModel plan) {
    final start = plan.effectiveStartDate;
    final end = plan.effectiveEndDate;
    if (start == null || end == null) return 'Choose a start and end date.';
    if (day(end).isBefore(day(start)) || plan.totalDays > 90) {
      return 'Choose a study period between 1 and 90 days.';
    }
    if (!allowsDate(start) || !allowsDate(end)) {
      return 'The selected period is no longer available. Choose a current or future study date.';
    }
    if (plan.selectedStudyDays == 0) {
      return 'Select a weekday within your study period.';
    }
    if (plan.totalDays == 1 &&
        day(start) == today &&
        !_isFuture(today, _lastMinute)) {
      return _todayTooShort;
    }
    return null;
  }

  bool _isFuture(DateTime date, int minute) =>
      timestamp(date, minute)?.isAfter(cutoff) ?? false;

  List<DateTime> _days(StudyPlanModel plan) {
    final start = plan.effectiveStartDate;
    if (start == null || plan.totalDays > 90) return [];
    return [
      for (var i = 0; i < plan.totalDays; i++)
        if (plan.weekdays.contains(day(start, i).weekday) &&
            !day(start, i).isBefore(today))
          day(start, i),
    ];
  }

  bool allowsTime(StudyPlanModel plan, int minute, {required bool isStart}) {
    if (minute < (isStart ? 0 : 1) ||
        minute > (isStart ? _lastMinute - 1 : _lastMinute)) {
      return false;
    }
    return _days(plan).any((date) {
      if (!isStart) return _isFuture(date, minute);
      // A start earlier today is valid when future minutes still exist.
      return timestamp(date, minute) != null && _isFuture(date, _lastMinute);
    });
  }

  /// Only newly selected times must be future times. An existing window may
  /// retain its original start while the schedule uses its remaining minutes.
  bool allowsPickerTime(StudyPlanModel plan, int minute, {required bool isStart}) {
    if (minute < (isStart ? 0 : 1) ||
        minute > (isStart ? _lastMinute - 1 : _lastMinute)) return false;
    return _days(plan).any((date) => _isFuture(date, minute));
  }

  String? timeSelectionError(StudyPlanModel plan, int minute, {required bool isStart}) {
    final other = isStart
        ? plan.activeEndHour * 60 + plan.activeEndMinute
        : plan.activeStartHour * 60 + plan.activeStartMinute;
    if (isStart ? minute >= other : minute <= other) {
      return isStart
          ? 'Start time must be before end time. Set a later end time first if needed.'
          : 'End time must be after start time. Set an earlier start time first if needed.';
    }
    if (allowsPickerTime(plan, minute, isStart: isStart)) {
      if (!isStart || allowsTime(plan, other, isStart: false)) return null;
      return 'Choose a later end time first, or select tomorrow.';
    }
    return plan.totalDays == 1 && _days(plan).contains(today)
        ? 'Choose a later time today. If there’s no time left, select tomorrow.'
        : 'This time isn’t available on your selected study days.';
  }

  int? remainingTodayMinutes(StudyPlanModel plan) {
    if (!_days(plan).contains(today)) return null;
    final start = timestamp(today, plan.activeStartHour * 60 + plan.activeStartMinute);
    final end = timestamp(today, plan.activeEndHour * 60 + plan.activeEndMinute);
    if (start == null || end == null) return 0;
    final eligible = cutoff.isAfter(start) ? cutoff : start;
    return end.isAfter(eligible) ? end.difference(eligible).inMinutes : 0;
  }

  StudySchedulePreview preview(
    StudyPlanModel plan, {
    bool checkQuantity = true,
  }) {
    final issue =
        dateError(plan) ?? _windowError(plan) ?? plan.validationErrorMessage;
    if (issue != null) return StudySchedulePreview(error: issue);
    final start = plan.activeStartHour * 60 + plan.activeStartMinute;
    final window = plan.activeWindowMinutes;
    final interval = plan.intervalMinutes;
    // Preserve the existing cadence on future dates.
    final count = (window ~/ interval).clamp(0, plan.maxNotifications);
    final byDay = <DateTime, List<DateTime>>{};
    for (final date in _days(plan)) {
      final slots = byDay[date] = [];
      var previous = timestamp(date, start);
      final end = start + window;
      final endTime = timestamp(date, end);
      if (previous == null) continue;
      if (date == today) {
        if (endTime == null || !endTime.isAfter(cutoff)) continue;
        var first = max(start, now.hour * 60 + now.minute + 1);
        while (first <= end && !_isFuture(date, first)) {
          first++;
        }
        final span = end - first;
        if (span < 0) continue;
        final amount = min(plan.maxNotifications, 1 + span ~/ interval);
        final cadence = max(interval, (span + 1 + amount ~/ 2) ~/ amount);
        final stride = amount == 1 ? 0 : min(cadence, span ~/ (amount - 1));
        DateTime? last;
        for (var index = 0; index < amount; index++) {
          final stamp = timestamp(date, first + index * stride);
          if (stamp != null && stamp.isAfter(cutoff) &&
              (last == null || stamp.difference(last).inMinutes >= interval)) {
            slots.add(stamp);
            last = stamp;
          }
        }
        continue;
      }
      if (count == 0 && previous.isAfter(cutoff) && endTime != null) {
        slots.add(previous);
        continue;
      }
      for (var slot = 1; slot <= count; slot++) {
        final stamp = timestamp(date, start + slot * window ~/ count);
        if (stamp == null ||
            !stamp.isAfter(cutoff) ||
            stamp.difference(previous!).inMinutes < interval) {
          continue;
        }
        slots.add(stamp);
        previous = stamp;
      }
    }
    final preview = StudySchedulePreview(slotsByDay: byDay);
    final total = preview.sessionCount;
    final items = total * plan.itemsPerSession;
    final isTodayOnly = plan.totalDays == 1 && byDay.containsKey(today);
    final error = switch (total) {
      0 when isTodayOnly => _todayTooShort,
      0 =>
        'No notifications fit. Choose a shorter interval, a wider window, or a different date.',
      > 240 =>
        'This plan exceeds 240 sessions. Reduce the duration or maximum notifications.',
      _ when checkQuantity && items > 1500 =>
        'This plan exceeds 1,500 items. Reduce the duration, maximum notifications, or quantity.',
      _ when checkQuantity => plan.capacityError(total),
      _ => null,
    };
    return StudySchedulePreview(slotsByDay: byDay, error: error);
  }

  List<DateTime> futureSlots(StudyPlanModel plan) => preview(plan).slots;

  bool _validWindow(StudyPlanModel plan) =>
      plan.activeStartHour * 60 + plan.activeStartMinute >= 0 &&
      plan.activeEndHour * 60 + plan.activeEndMinute <= _lastMinute &&
      plan.activeWindowMinutes > 0;

  String? windowError(
    StudyPlanModel plan, {
    bool checkFrequency = true,
    bool checkQuantity = true,
  }) {
    if (!checkFrequency) return _windowError(plan);
    final result = preview(plan, checkQuantity: checkQuantity);
    if (result.needsConfirmation(plan)) {
      return 'Fewer notifications fit than requested. Confirm the available sessions in Step 5 or adjust the schedule.';
    }
    return result.error;
  }

  String? _windowError(StudyPlanModel plan) {
    final sameDayToday = plan.totalDays == 1 && _days(plan).contains(today);
    if (!_validWindow(plan)) return 'End time must be after start time.';
    final from = plan.activeStartHour * 60 + plan.activeStartMinute;
    final to = plan.activeEndHour * 60 + plan.activeEndMinute;
    if (!allowsTime(plan, from, isStart: true) ||
        !allowsTime(plan, to, isStart: false)) {
      return sameDayToday
          ? 'No time remains in this window today. Choose a later end time or select tomorrow.'
          : 'Your selected time is unavailable. Choose another time or a future study date.';
    }
    return null;
  }
}
