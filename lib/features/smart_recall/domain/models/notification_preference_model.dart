enum RecallLearningMode {
  keyConcepts,
  mcqs,
  flashcards,
  mixed;

  String get label {
    switch (this) {
      case RecallLearningMode.keyConcepts:
        return 'Key Concepts';
      case RecallLearningMode.mcqs:
        return 'MCQs';
      case RecallLearningMode.flashcards:
        return 'Flashcards';
      case RecallLearningMode.mixed:
        return 'Mixed (Recommended)';
    }
  }
}

class NotificationPreferenceModel {
  final int dailyNotificationCount;
  final int minIntervalMinutes;
  final int activeHoursStartHour;
  final int activeHoursEndHour;
  final RecallLearningMode learningMode;
  final bool adaptiveRevisionEnabled;
  final bool quietHoursEnabled;
  final String? focusedSubjectId;
  final bool isPaused;

  const NotificationPreferenceModel({
    this.dailyNotificationCount = 4,
    this.minIntervalMinutes = 60,
    this.activeHoursStartHour = 9,
    this.activeHoursEndHour = 21,
    this.learningMode = RecallLearningMode.mixed,
    this.adaptiveRevisionEnabled = true,
    this.quietHoursEnabled = true,
    this.focusedSubjectId,
    this.isPaused = false,
  });

  /// Validates that the active window can fit the desired notifications with the minimum interval
  bool get isValidSchedule {
    if (activeHoursEndHour <= activeHoursStartHour) return false;
    final totalActiveMinutes = (activeHoursEndHour - activeHoursStartHour) * 60;
    final requiredMinutes = (dailyNotificationCount - 1) * minIntervalMinutes;
    return totalActiveMinutes >= requiredMinutes && dailyNotificationCount > 0;
  }

  NotificationPreferenceModel copyWith({
    int? dailyNotificationCount,
    int? minIntervalMinutes,
    int? activeHoursStartHour,
    int? activeHoursEndHour,
    RecallLearningMode? learningMode,
    bool? adaptiveRevisionEnabled,
    bool? quietHoursEnabled,
    String? focusedSubjectId,
    bool? isPaused,
  }) {
    return NotificationPreferenceModel(
      dailyNotificationCount:
          dailyNotificationCount ?? this.dailyNotificationCount,
      minIntervalMinutes: minIntervalMinutes ?? this.minIntervalMinutes,
      activeHoursStartHour: activeHoursStartHour ?? this.activeHoursStartHour,
      activeHoursEndHour: activeHoursEndHour ?? this.activeHoursEndHour,
      learningMode: learningMode ?? this.learningMode,
      adaptiveRevisionEnabled:
          adaptiveRevisionEnabled ?? this.adaptiveRevisionEnabled,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      focusedSubjectId: focusedSubjectId ?? this.focusedSubjectId,
      isPaused: isPaused ?? this.isPaused,
    );
  }
}
