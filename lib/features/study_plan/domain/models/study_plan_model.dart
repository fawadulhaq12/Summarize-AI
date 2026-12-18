import 'package:flutter/material.dart';

enum LearningMode {
  quiz('Quiz', Icons.quiz_outlined),
  flashcards('Flashcards', Icons.style_outlined),
  summary('Summary', Icons.short_text_rounded),
  keyPoints('Key Points', Icons.psychology_outlined);

  final String label;
  final IconData icon;
  const LearningMode(this.label, this.icon);
}

enum StudyIntervalUnit {
  minutes('Minutes', 1),
  hours('Hours', 60);

  const StudyIntervalUnit(this.label, this.minutesPerUnit);
  final String label;
  final int minutesPerUnit;
}

class StudyPlanModel {
  // Existing FastAPI scheduling limits.
  static const maxIntervalMinutes = 720;
  static const maxDailyNotifications = 60;
  final String id;
  final String? documentId;
  final String? documentTitle;
  final String? fileName;
  final int? fileSize;
  final LearningMode? contentType;
  final DateTime? date;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? wordCount;
  final int? pageCount;
  final int activeStartHour;
  final int activeStartMinute;
  final int activeEndHour;
  final int activeEndMinute;
  final int _presetInterval;
  final int _notificationCount;
  final StudyIntervalUnit? customIntervalUnit;
  final String customIntervalInput;
  final String? notificationCountInput;
  final List<int> confirmedSlots;
  final bool notificationsEnabled;
  final Set<int> weekdays;
  final Map<String, String> topicIds;
  
  // Phase 3 configuration state
  final int flashcardCount;
  final List<String> availableTopics;
  final Set<String> selectedTopics;
  
  // Quiz configuration state
  final int quizQuestionCount;
  final String quizDifficulty;
  final bool difficultyLocked;
  final String quizQuestionType;
  
  // Summary & Key Points configuration state
  final String summaryLength;
  final int keyPointCount;

  const StudyPlanModel({
    required this.id,
    this.documentId,
    this.documentTitle,
    this.fileName,
    this.fileSize,
    this.contentType,
    this.date,
    this.startDate,
    this.endDate,
    this.wordCount,
    this.pageCount,
    this.activeStartHour = 9,
    this.activeStartMinute = 0,
    this.activeEndHour = 14,
    this.activeEndMinute = 0,
    int intervalMinutes = 10,
    int maxNotifications = 20,
    this.customIntervalUnit,
    this.customIntervalInput = '',
    this.notificationCountInput,
    this.confirmedSlots = const [],
    this.notificationsEnabled = true,
    this.weekdays = const {1, 2, 3, 4, 5, 6, 7},
    this.topicIds = const {},
    this.flashcardCount = 10,
    this.availableTopics = const [
      'Foundational Overview',
      'Core Mechanisms',
      'Key Applications',
      'Exam High-Yield Points',
    ],
    this.selectedTopics = const {
      'Foundational Overview',
      'Core Mechanisms',
      'Key Applications',
      'Exam High-Yield Points',
    },
    this.quizQuestionCount = 5,
    this.quizDifficulty = 'Medium',
    this.difficultyLocked = false,
    this.quizQuestionType = 'Single-Answer Multiple Choice',
    this.summaryLength = 'Short',
    this.keyPointCount = 5,
  }) : _presetInterval = intervalMinutes, _notificationCount = maxNotifications;

  static int _positiveNumber(String input, int limit) {
    if (!RegExp(r'^[0-9]+$').hasMatch(input)) return 0;
    final value = int.tryParse(input);
    return value != null && value > 0 && value <= limit ? value : 0;
  }

  int get intervalMinutes {
    final unit = customIntervalUnit;
    if (unit == null) return _presetInterval;
    return _positiveNumber(
      customIntervalInput,
      maxIntervalMinutes ~/ unit.minutesPerUnit,
    ) * unit.minutesPerUnit;
  }

  int get maxNotifications => notificationCountInput == null
      ? _notificationCount
      : _positiveNumber(notificationCountInput!, maxDailyNotifications);

  String get notificationCountText => notificationCountInput ?? '$_notificationCount';

  int get itemsPerSession => switch (contentType) {
    LearningMode.quiz => quizQuestionCount,
    LearningMode.flashcards => flashcardCount,
    LearningMode.keyPoints => keyPointCount,
    LearningMode.summary || null => 1,
  };

  /// Resolved start date, backwards-compatible with legacy single-date [date].
  DateTime? get effectiveStartDate => startDate ?? date;

  /// Resolved end date, backwards-compatible with [startDate] and legacy [date].
  DateTime? get effectiveEndDate => endDate ?? (startDate == null ? date : null);

  /// Inclusive number of days covered by the study period.
  int get totalDays {
    final s = effectiveStartDate;
    final e = effectiveEndDate;
    if (s == null || e == null) return 1;
    final start = DateTime.utc(s.year, s.month, s.day);
    final end = DateTime.utc(e.year, e.month, e.day);
    final diff = end.difference(start).inDays + 1;
    return diff > 0 ? diff : 1;
  }

  /// Total notification count potential across the entire plan period.
  int get selectedStudyDays {
    final start = effectiveStartDate;
    if (start == null) return 0;
    return List.generate(
      totalDays,
      (index) => DateTime(start.year, start.month, start.day + index),
    ).where((day) => weekdays.contains(day.weekday)).length;
  }

  int get totalPlanNotifications => maxNotifications * selectedStudyDays;

  StudyPlanModel copyWith({
    String? id,
    String? documentId,
    String? documentTitle,
    String? fileName,
    int? fileSize,
    LearningMode? contentType,
    DateTime? date,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    int? wordCount,
    int? pageCount,
    int? activeStartHour,
    int? activeStartMinute,
    int? activeEndHour,
    int? activeEndMinute,
    int? intervalMinutes,
    int? maxNotifications,
    StudyIntervalUnit? customIntervalUnit,
    String? customIntervalInput,
    String? notificationCountInput,
    List<int>? confirmedSlots,
    bool? notificationsEnabled,
    Set<int>? weekdays,
    Map<String, String>? topicIds,
    bool clearDocument = false,
    int? flashcardCount,
    List<String>? availableTopics,
    Set<String>? selectedTopics,
    int? quizQuestionCount,
    String? quizDifficulty,
    bool? difficultyLocked,
    String? quizQuestionType,
    String? summaryLength,
    int? keyPointCount,
  }) {
    return StudyPlanModel(
      id: id ?? this.id,
      documentId: clearDocument ? null : documentId ?? this.documentId,
      documentTitle: clearDocument ? null : documentTitle ?? this.documentTitle,
      fileName: clearDocument ? null : fileName ?? this.fileName,
      fileSize: clearDocument ? null : fileSize ?? this.fileSize,
      contentType: contentType ?? this.contentType,
      date: date ?? this.date,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      wordCount: clearDocument ? null : wordCount ?? this.wordCount,
      pageCount: clearDocument ? null : pageCount ?? this.pageCount,
      activeStartHour: activeStartHour ?? this.activeStartHour,
      activeStartMinute: activeStartMinute ?? this.activeStartMinute,
      activeEndHour: activeEndHour ?? this.activeEndHour,
      activeEndMinute: activeEndMinute ?? this.activeEndMinute,
      intervalMinutes: intervalMinutes ?? _presetInterval,
      maxNotifications: maxNotifications ?? _notificationCount,
      customIntervalUnit: intervalMinutes == null
          ? customIntervalUnit ?? this.customIntervalUnit
          : null,
      customIntervalInput: intervalMinutes == null
          ? customIntervalInput ?? this.customIntervalInput
          : '',
      notificationCountInput: maxNotifications == null
          ? notificationCountInput ?? this.notificationCountInput
          : null,
      confirmedSlots: confirmedSlots ?? this.confirmedSlots,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      weekdays: weekdays ?? this.weekdays,
      topicIds: topicIds ?? this.topicIds,
      flashcardCount: flashcardCount ?? this.flashcardCount,
      availableTopics: availableTopics ?? this.availableTopics,
      selectedTopics: selectedTopics ?? this.selectedTopics,
      quizQuestionCount: quizQuestionCount ?? this.quizQuestionCount,
      quizDifficulty: quizDifficulty ?? this.quizDifficulty,
      difficultyLocked: difficultyLocked ?? this.difficultyLocked,
      quizQuestionType: quizQuestionType ?? this.quizQuestionType,
      summaryLength: summaryLength ?? this.summaryLength,
      keyPointCount: keyPointCount ?? this.keyPointCount,
    );
  }

  int get activeWindowMinutes {
    final start = activeStartHour * 60 + activeStartMinute;
    final end = activeEndHour * 60 + activeEndMinute;
    if (end <= start) return 0;
    return end - start;
  }

  bool get isScheduleValid => validationErrorMessage == null;

  String? get validationErrorMessage {
    if (activeWindowMinutes <= 0) {
      return 'End time must be after start time.';
    }
    if (intervalMinutes < 1 || intervalMinutes > maxIntervalMinutes) {
      final unit = customIntervalUnit ?? StudyIntervalUnit.minutes;
      return 'Enter a whole-number interval from 1 to ${maxIntervalMinutes ~/ unit.minutesPerUnit} ${unit.label.toLowerCase()}.';
    }
    if (maxNotifications < 1 || maxNotifications > maxDailyNotifications) {
      return 'Enter a whole-number maximum from 1 to $maxDailyNotifications notifications per day.';
    }
    final s = effectiveStartDate;
    final e = effectiveEndDate;
    if (s != null && e != null) {
      final start = DateTime(s.year, s.month, s.day);
      final end = DateTime(e.year, e.month, e.day);
      if (end.isBefore(start)) {
        return 'End date cannot be before start date.';
      }
    }
    return null;
  }

}
