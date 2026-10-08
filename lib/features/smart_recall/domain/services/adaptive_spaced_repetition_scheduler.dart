import 'dart:math';
import '../models/notification_preference_model.dart';
import '../models/recall_item_model.dart';

class SpacedRepetitionResult {
  final int nextIntervalDays;
  final int repetitions;
  final double nextEaseFactor;
  final DateTime nextDueDate;

  const SpacedRepetitionResult({
    required this.nextIntervalDays,
    required this.repetitions,
    required this.nextEaseFactor,
    required this.nextDueDate,
  });
}

class AdaptiveSpacedRepetitionScheduler {
  const AdaptiveSpacedRepetitionScheduler();

  /// Calculates the next review interval and ease factor based on performance feedback.
  SpacedRepetitionResult calculateNextReview({
    required int currentInterval,
    required int repetitions,
    required double currentEaseFactor,
    required RecallRating rating,
    DateTime? fromDate,
  }) {
    final baseDate = fromDate ?? DateTime.now();
    int nextInterval;
    int nextRepetitions;
    double nextEase;

    switch (rating) {
      case RecallRating.again:
        nextRepetitions = 0;
        nextInterval = 1;
        nextEase = max(1.3, currentEaseFactor - 0.20);
        break;

      case RecallRating.hard:
        nextRepetitions = repetitions + 1;
        nextInterval = max(1, (currentInterval * 1.2).round());
        nextEase = max(1.3, currentEaseFactor - 0.15);
        break;

      case RecallRating.good:
        nextRepetitions = repetitions + 1;
        if (nextRepetitions == 1) {
          nextInterval = 1;
        } else if (nextRepetitions == 2) {
          nextInterval = 6;
        } else {
          nextInterval = max(1, (currentInterval * currentEaseFactor).round());
        }
        nextEase = currentEaseFactor;
        break;

      case RecallRating.easy:
        nextRepetitions = repetitions + 1;
        if (nextRepetitions == 1) {
          nextInterval = 2;
        } else if (nextRepetitions == 2) {
          nextInterval = 7;
        } else {
          nextInterval = max(
            1,
            (currentInterval * currentEaseFactor * 1.3).round(),
          );
        }
        nextEase = min(3.0, currentEaseFactor + 0.15);
        break;
    }

    final nextDue = baseDate.add(Duration(days: nextInterval));

    return SpacedRepetitionResult(
      nextIntervalDays: nextInterval,
      repetitions: nextRepetitions,
      nextEaseFactor: double.parse(nextEase.toStringAsFixed(2)),
      nextDueDate: nextDue,
    );
  }

  /// Determines if a specific DateTime falls within configured quiet hours.
  bool isInQuietHours(DateTime dateTime, NotificationPreferenceModel prefs) {
    if (!prefs.quietHoursEnabled) return false;
    final hour = dateTime.hour;
    // Quiet hours are outside active hours
    if (prefs.activeHoursStartHour < prefs.activeHoursEndHour) {
      return hour < prefs.activeHoursStartHour ||
          hour >= prefs.activeHoursEndHour;
    } else {
      // Overnight active window (e.g. 20:00 to 04:00)
      return hour < prefs.activeHoursStartHour &&
          hour >= prefs.activeHoursEndHour;
    }
  }

  /// Calculates scheduled notification time slots for today within active hours.
  List<DateTime> calculateDailySlots({
    required DateTime date,
    required NotificationPreferenceModel prefs,
  }) {
    if (prefs.isPaused || !prefs.isValidSchedule) return [];

    final slots = <DateTime>[];
    final totalWindowMinutes =
        (prefs.activeHoursEndHour - prefs.activeHoursStartHour) * 60;
    final count = prefs.dailyNotificationCount;

    if (count == 1) {
      // Center in window
      final middleHour =
          (prefs.activeHoursStartHour + prefs.activeHoursEndHour) ~/ 2;
      slots.add(DateTime(date.year, date.month, date.day, middleHour, 0));
      return slots;
    }

    final stepMinutes = totalWindowMinutes ~/ count;

    for (int i = 0; i < count; i++) {
      final slotMinutes =
          (prefs.activeHoursStartHour * 60) +
          (i * stepMinutes) +
          (stepMinutes ~/ 2);
      final hour = slotMinutes ~/ 60;
      final minute = slotMinutes % 60;
      slots.add(DateTime(date.year, date.month, date.day, hour, minute));
    }

    return slots;
  }

  /// Distributes a single global notification budget across multiple active subjects.
  /// If budget is 4 and 2 subjects are active, each subject receives 2 slots.
  Map<String, List<RecallItemModel>> distributeBudgetAcrossSubjects({
    required List<RecallItemModel> dueItems,
    required int dailyBudget,
    String? focusedSubjectId,
  }) {
    if (dueItems.isEmpty || dailyBudget <= 0) return {};

    // If focused on a single subject, filter to that subject only
    final pool = focusedSubjectId != null
        ? dueItems.where((item) => item.subjectId == focusedSubjectId).toList()
        : List<RecallItemModel>.from(dueItems);

    if (pool.isEmpty) return {};

    // Group items by subject
    final Map<String, List<RecallItemModel>> bySubject = {};
    for (final item in pool) {
      bySubject.putIfAbsent(item.subjectId, () => []).add(item);
    }

    final subjects = bySubject.keys.toList();
    final Map<String, List<RecallItemModel>> result = {};
    for (final s in subjects) {
      result[s] = [];
    }

    // Round-robin distribution up to daily budget
    int allocated = 0;
    int subjectIndex = 0;

    while (allocated < dailyBudget) {
      bool anyAddedInPass = false;
      for (int i = 0; i < subjects.length; i++) {
        if (allocated >= dailyBudget) break;
        final currentSubject = subjects[(subjectIndex + i) % subjects.length];
        final subjectItems = bySubject[currentSubject]!;
        final alreadySelected = result[currentSubject]!.length;

        if (alreadySelected < subjectItems.length) {
          result[currentSubject]!.add(subjectItems[alreadySelected]);
          allocated++;
          anyAddedInPass = true;
        }
      }
      subjectIndex++;
      if (!anyAddedInPass) break; // Exhausted available items
    }

    // Remove empty entries
    result.removeWhere((_, items) => items.isEmpty);
    return result;
  }
}
