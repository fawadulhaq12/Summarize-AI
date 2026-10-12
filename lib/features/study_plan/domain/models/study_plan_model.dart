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

class StudyPlanModel {
  final String id;
  final String? documentId;
  final String? documentTitle;
  final String? fileName;
  final int? fileSize;
  final Set<LearningMode> learningModes;
  final DateTime? date;
  final int activeStartHour;
  final int activeStartMinute;
  final int activeEndHour;
  final int activeEndMinute;
  final int intervalMinutes;
  final int maxNotifications;
  final bool notificationsEnabled;
  
  // Phase 3 configuration state
  final int flashcardCount;
  final List<String> availableTopics;
  final Set<String> selectedTopics;
  
  // Quiz configuration state
  final int quizQuestionCount;
  final String quizDifficulty;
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
    this.learningModes = const {},
    this.date,
    this.activeStartHour = 9,
    this.activeStartMinute = 0,
    this.activeEndHour = 14,
    this.activeEndMinute = 0,
    this.intervalMinutes = 10,
    this.maxNotifications = 20,
    this.notificationsEnabled = true,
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
    this.quizQuestionType = 'Single-Answer Multiple Choice',
    this.summaryLength = 'Short',
    this.keyPointCount = 5,
  });

  StudyPlanModel copyWith({
    String? id,
    String? documentId,
    String? documentTitle,
    String? fileName,
    int? fileSize,
    Set<LearningMode>? learningModes,
    DateTime? date,
    int? activeStartHour,
    int? activeStartMinute,
    int? activeEndHour,
    int? activeEndMinute,
    int? intervalMinutes,
    int? maxNotifications,
    bool? notificationsEnabled,
    int? flashcardCount,
    List<String>? availableTopics,
    Set<String>? selectedTopics,
    int? quizQuestionCount,
    String? quizDifficulty,
    String? quizQuestionType,
    String? summaryLength,
    int? keyPointCount,
  }) {
    return StudyPlanModel(
      id: id ?? this.id,
      documentId: documentId ?? this.documentId,
      documentTitle: documentTitle ?? this.documentTitle,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
      learningModes: learningModes ?? this.learningModes,
      date: date ?? this.date,
      activeStartHour: activeStartHour ?? this.activeStartHour,
      activeStartMinute: activeStartMinute ?? this.activeStartMinute,
      activeEndHour: activeEndHour ?? this.activeEndHour,
      activeEndMinute: activeEndMinute ?? this.activeEndMinute,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      maxNotifications: maxNotifications ?? this.maxNotifications,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      flashcardCount: flashcardCount ?? this.flashcardCount,
      availableTopics: availableTopics ?? this.availableTopics,
      selectedTopics: selectedTopics ?? this.selectedTopics,
      quizQuestionCount: quizQuestionCount ?? this.quizQuestionCount,
      quizDifficulty: quizDifficulty ?? this.quizDifficulty,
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

  int get maxPossibleNotifications {
    if (intervalMinutes <= 0) return 0;
    return (activeWindowMinutes / intervalMinutes).floor();
  }

  bool get isScheduleValid {
    if (activeWindowMinutes <= 0) return false;
    if (maxNotifications > maxPossibleNotifications) return false;
    return true;
  }

  String? get validationErrorMessage {
    if (activeWindowMinutes <= 0) {
      return 'End time must be after start time.';
    }
    if (maxNotifications > maxPossibleNotifications) {
      return 'Only $maxPossibleNotifications notifications fit between ${_formatTime(activeStartHour, activeStartMinute)} and ${_formatTime(activeEndHour, activeEndMinute)} at $intervalMinutes-minute intervals.';
    }
    return null;
  }

  String _formatTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }
}
