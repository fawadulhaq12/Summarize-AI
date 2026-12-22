import 'package:flutter/material.dart';
import '../../../../core/widgets/learning_category_icon.dart';

enum LearningMode {
  quiz(LearningCategory.quiz),
  flashcards(LearningCategory.flashcards),
  summary(LearningCategory.summary),
  keyPoints(LearningCategory.keyPoints);

  const LearningMode(this.category);
  final LearningCategory category;
  String get label => category.label;
  IconData get icon => category.icon;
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
  final Map<String, int> topicRequirements;
  final Map<String, int> topicWordCounts;
  final Map<String, int> topicDistinctItems;
  final Map<String, Map<String, bool>> topicEvidence;
  
  // Phase 3 configuration state
  final int flashcardCount;
  final List<String> availableTopics;
  final Set<String> selectedTopics;
  
  // Quiz configuration state
  final int quizQuestionCount;
  final bool requireDistinctQuizQuestions;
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
    this.topicRequirements = const {},
    this.topicWordCounts = const {},
    this.topicDistinctItems = const {},
    this.topicEvidence = const {},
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
    this.quizQuestionCount = 1,
    this.requireDistinctQuizQuestions = true,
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

  bool get _focusedEvidence => topicEvidence.isNotEmpty && selectedTopics.length < topicIds.length;

  Map<String, Map<String, bool>> get _selectedEvidence {
    final seen = <String>{};
    return {
      for (final topic in topicIds.keys.where(selectedTopics.contains))
        topic: {for (final entry in (topicEvidence[topic] ?? const <String, bool>{}).entries)
          if (seen.add(entry.key)) entry.key: entry.value},
    };
  }

  int? get estimatedDistinctItems {
    if (contentType == LearningMode.summary) return 1;
    if (topicDistinctItems.isEmpty || selectedTopics.isEmpty) return null;
    final total = _focusedEvidence
        ? _selectedEvidence.values.fold(0, (sum, units) => sum + units.length)
        : selectedTopics.fold(0, (sum, topic) => sum + (topicDistinctItems[topic] ?? 0));
    return total > 0 ? total : selectedTopics.length;
  }

  String? capacityError(int reminders) {
    final limit = estimatedDistinctItems;
    if (limit != null && itemsPerSession > limit) {
      return 'Choose up to $limit distinct items per reminder for this material, or select more concepts.';
    }
    if (limit != null && contentType == LearningMode.quiz &&
        requireDistinctQuizQuestions && reminders * itemsPerSession > limit) {
      return 'Your material supports about $limit distinct quiz questions. Use fewer reminders or questions per reminder, or select more concepts.';
    }
    final required = requiredLearningSlots;
    if (reminders * itemsPerSession < required) {
      final needed = (required + itemsPerSession - 1) ~/ itemsPerSession;
      if (contentType == LearningMode.summary) {
        for (final length in ['Medium', 'Detailed']) {
          final candidate = copyWith(summaryLength: length);
          if (candidate.requiredLearningSlots < required && candidate.requiredLearningSlots <= reminders) {
            return 'This material needs about $needed reminders with your current summary length. Choose $length summaries or add reminders.';
          }
        }
      } else if (reminders > 0) {
        final perReminder = (required + reminders - 1) ~/ reminders;
        final maximum = contentType == LearningMode.keyPoints ? 20 : 50;
        if (perReminder <= maximum && (limit == null || perReminder <= limit)) {
          return 'This material needs about $needed reminders at your selected quantity. Choose $perReminder items per reminder or add reminders.';
        }
      }
      return 'This material needs about $needed reminders at your selected quantity. Add reminders or adjust content settings.';
    }
    return null;
  }

  int get requiredLearningSlots {
    if (topicIds.isEmpty) return 0;
    final grouping = contentType == LearningMode.summary
        ? switch (summaryLength) { 'Medium' => 4, 'Detailed' => 8, _ => 2 }
        : 1;
    if (topicWordCounts.isNotEmpty) {
      final chosen = topicIds.keys.where(selectedTopics.contains).toList();
      final evidence = _focusedEvidence ? _selectedEvidence : null;
      int estimate(String topic) {
        if (evidence == null) return topicRequirements[topic] ?? 1;
        final units = evidence[topic] ?? const <String, bool>{};
        final essential = units.values.where((value) => value).length;
        return units.isEmpty ? 0 : essential.clamp(1, units.length);
      }
      final meaningful = chosen.where((topic) => estimate(topic) > 0).toList();
      final topics = meaningful.isEmpty ? chosen : meaningful;
      int required(String topic) => estimate(topic).clamp(1, 1000000);
      if (contentType != LearningMode.summary) {
        return topics.fold(0, (total, topic) => total + required(topic));
      }
      final (sectionLimit, wordLimit) = switch (summaryLength) {
        'Medium' => (3, 320), 'Detailed' => (4, 640), _ => (2, 180),
      };
      var total = 0, sections = 0, words = 0, units = 0;
      for (final topic in topics) {
        final count = topicWordCounts[topic] ?? 0;
        final amount = required(topic);
        if (sections > 0 && (sections >= sectionLimit || words + count > wordLimit || units + amount > grouping)) {
          total += (units + grouping - 1) ~/ grouping;
          sections = words = units = 0;
        }
        sections++;
        words += count;
        units += amount;
      }
      return total + (units + grouping - 1) ~/ grouping;
    }
    return selectedTopics.fold(0, (total, topic) {
      final units = topicRequirements[topic] ?? 1;
      return total + (units + grouping - 1) ~/ grouping;
    });
  }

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

  Set<int> get applicableWeekdays => weekdaysInRange(effectiveStartDate, effectiveEndDate);

  static Set<int> weekdaysInRange(DateTime? start, DateTime? end) {
    if (start == null || end == null) return {};
    final first = DateTime.utc(start.year, start.month, start.day);
    final last = DateTime.utc(end.year, end.month, end.day);
    final count = last.difference(first).inDays + 1;
    return {for (var i = 0; i < count && i < 7; i++) first.add(Duration(days: i)).weekday};
  }

  String get windowDurationLabel => durationLabel(activeWindowMinutes);

  static String durationLabel(int minutes) {
    final hours = minutes ~/ 60;
    final remainder = minutes % 60;
    return [if (hours > 0) '$hours ${hours == 1 ? 'hour' : 'hours'}', if (remainder > 0 || hours == 0) '$remainder ${remainder == 1 ? 'minute' : 'minutes'}'].join(' ');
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
    Map<String, int>? topicRequirements,
    Map<String, int>? topicWordCounts,
    Map<String, int>? topicDistinctItems,
    Map<String, Map<String, bool>>? topicEvidence,
    bool clearDocument = false,
    int? flashcardCount,
    List<String>? availableTopics,
    Set<String>? selectedTopics,
    int? quizQuestionCount,
    bool? requireDistinctQuizQuestions,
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
      topicRequirements: clearDocument ? const {} : topicRequirements ?? this.topicRequirements,
      topicWordCounts: clearDocument ? const {} : topicWordCounts ?? this.topicWordCounts,
      topicDistinctItems: clearDocument ? const {} : topicDistinctItems ?? this.topicDistinctItems,
      topicEvidence: clearDocument ? const {} : topicEvidence ?? this.topicEvidence,
      flashcardCount: flashcardCount ?? this.flashcardCount,
      availableTopics: availableTopics ?? this.availableTopics,
      selectedTopics: selectedTopics ?? this.selectedTopics,
      quizQuestionCount: quizQuestionCount ?? this.quizQuestionCount,
      requireDistinctQuizQuestions: requireDistinctQuizQuestions ?? this.requireDistinctQuizQuestions,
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
