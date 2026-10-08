import 'package:flutter/material.dart';

enum LearningMode {
  mcqs('MCQs Practice', Icons.quiz_outlined),
  flashcards('Flashcards Review', Icons.style_outlined),
  keyConcepts('Key Concepts', Icons.psychology_outlined),
  mixed('Mixed Adaptive Mode', Icons.auto_awesome_outlined);

  final String label;
  final IconData icon;
  const LearningMode(this.label, this.icon);
}

class StudyPlanModel {
  final String id;
  final String documentId;
  final String documentTitle;
  final LearningMode learningMode;
  final int dailyReminderCount;
  final int minIntervalMinutes;
  final int activeStartHour;
  final int activeStartMinute;
  final int activeEndHour;
  final int activeEndMinute;
  final DateTime startDate;
  final DateTime? endDate;
  final bool isOngoing;
  final bool notificationsEnabled;

  const StudyPlanModel({
    required this.id,
    required this.documentId,
    required this.documentTitle,
    this.learningMode = LearningMode.mixed,
    this.dailyReminderCount = 3,
    this.minIntervalMinutes = 120,
    this.activeStartHour = 9,
    this.activeStartMinute = 0,
    this.activeEndHour = 18,
    this.activeEndMinute = 0,
    required this.startDate,
    this.endDate,
    this.isOngoing = true,
    this.notificationsEnabled = true,
  });

  StudyPlanModel copyWith({
    String? id,
    String? documentId,
    String? documentTitle,
    LearningMode? learningMode,
    int? dailyReminderCount,
    int? minIntervalMinutes,
    int? activeStartHour,
    int? activeStartMinute,
    int? activeEndHour,
    int? activeEndMinute,
    DateTime? startDate,
    DateTime? endDate,
    bool? isOngoing,
    bool? notificationsEnabled,
  }) {
    return StudyPlanModel(
      id: id ?? this.id,
      documentId: documentId ?? this.documentId,
      documentTitle: documentTitle ?? this.documentTitle,
      learningMode: learningMode ?? this.learningMode,
      dailyReminderCount: dailyReminderCount ?? this.dailyReminderCount,
      minIntervalMinutes: minIntervalMinutes ?? this.minIntervalMinutes,
      activeStartHour: activeStartHour ?? this.activeStartHour,
      activeStartMinute: activeStartMinute ?? this.activeStartMinute,
      activeEndHour: activeEndHour ?? this.activeEndHour,
      activeEndMinute: activeEndMinute ?? this.activeEndMinute,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isOngoing: isOngoing ?? this.isOngoing,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    );
  }

  int get activeWindowMinutes {
    final start = activeStartHour * 60 + activeStartMinute;
    final end = activeEndHour * 60 + activeEndMinute;
    if (end <= start) return 0;
    return end - start;
  }

  int get requiredWindowMinutes {
    if (dailyReminderCount <= 1) return 30;
    return (dailyReminderCount - 1) * minIntervalMinutes;
  }

  bool get isScheduleValid {
    if (activeWindowMinutes < 30) return false;
    return activeWindowMinutes >= requiredWindowMinutes;
  }

  String? get validationErrorMessage {
    if (activeWindowMinutes <= 0) {
      return 'Active study end time must be later than start time.';
    }
    if (activeWindowMinutes < requiredWindowMinutes) {
      final windowHours = (activeWindowMinutes / 60).toStringAsFixed(1);
      final reqHours = (requiredWindowMinutes / 60).toStringAsFixed(1);
      return '$dailyReminderCount reminders with a $minIntervalMinutes-minute interval requires at least $reqHours hours, but your active study window is only $windowHours hours.';
    }
    return null;
  }
}
