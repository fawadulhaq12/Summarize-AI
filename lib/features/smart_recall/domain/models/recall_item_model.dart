import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';

enum RecallItemType {
  keyConcept,
  mcqChallenge,
  flashcard,
  weakConcept,
  dailyReport;

  String get label {
    switch (this) {
      case RecallItemType.keyConcept:
        return 'Key Concept';
      case RecallItemType.mcqChallenge:
        return 'MCQ Challenge';
      case RecallItemType.flashcard:
        return 'Flashcard';
      case RecallItemType.weakConcept:
        return 'Weak Concept';
      case RecallItemType.dailyReport:
        return 'Daily Report';
    }
  }

  IconData get icon {
    switch (this) {
      case RecallItemType.keyConcept:
        return Icons.lightbulb_rounded;
      case RecallItemType.mcqChallenge:
        return LearningCategoryIcons.quiz;
      case RecallItemType.flashcard:
        return LearningCategoryIcons.flashcards;
      case RecallItemType.weakConcept:
        return Icons.warning_amber_rounded;
      case RecallItemType.dailyReport:
        return Icons.insights_rounded;
    }
  }

  Color get color {
    switch (this) {
      case RecallItemType.keyConcept:
        return const Color(0xFF3B82F6);
      case RecallItemType.mcqChallenge:
        return const Color(0xFF8B5CF6);
      case RecallItemType.flashcard:
        return const Color(0xFFF59E0B);
      case RecallItemType.weakConcept:
        return const Color(0xFFEF4444);
      case RecallItemType.dailyReport:
        return const Color(0xFF10B981);
    }
  }
}

enum RecallRating {
  again,
  hard,
  good,
  easy;

  String get label {
    switch (this) {
      case RecallRating.again:
        return 'Again';
      case RecallRating.hard:
        return 'Hard';
      case RecallRating.good:
        return 'Good';
      case RecallRating.easy:
        return 'Easy';
    }
  }
}

class RecallItemModel {
  final String id;
  final RecallItemType type;
  final String title;
  final String body;
  final String subjectId;
  final String subjectName;
  final String documentId;
  final String documentTitle;
  final String? chapterId;
  final String? topicId;
  final String? conceptId;
  final String? questionId;
  final String? flashcardId;
  final DateTime dueDate;
  final String difficulty;
  final int intervalDays;
  final int repetitions;
  final double easeFactor;
  final DateTime? lastReviewedAt;
  final bool isCompleted;

  const RecallItemModel({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.subjectId,
    required this.subjectName,
    required this.documentId,
    required this.documentTitle,
    this.chapterId,
    this.topicId,
    this.conceptId,
    this.questionId,
    this.flashcardId,
    required this.dueDate,
    this.difficulty = 'Medium',
    this.intervalDays = 1,
    this.repetitions = 0,
    this.easeFactor = 2.5,
    this.lastReviewedAt,
    this.isCompleted = false,
  });

  bool get isDueToday {
    final now = DateTime.now();
    return dueDate.isBefore(now) ||
        (dueDate.year == now.year &&
            dueDate.month == now.month &&
            dueDate.day == now.day);
  }

  RecallItemModel copyWith({
    String? id,
    RecallItemType? type,
    String? title,
    String? body,
    String? subjectId,
    String? subjectName,
    String? documentId,
    String? documentTitle,
    String? chapterId,
    String? topicId,
    String? conceptId,
    String? questionId,
    String? flashcardId,
    DateTime? dueDate,
    String? difficulty,
    int? intervalDays,
    int? repetitions,
    double? easeFactor,
    DateTime? lastReviewedAt,
    bool? isCompleted,
  }) {
    return RecallItemModel(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      body: body ?? this.body,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      documentId: documentId ?? this.documentId,
      documentTitle: documentTitle ?? this.documentTitle,
      chapterId: chapterId ?? this.chapterId,
      topicId: topicId ?? this.topicId,
      conceptId: conceptId ?? this.conceptId,
      questionId: questionId ?? this.questionId,
      flashcardId: flashcardId ?? this.flashcardId,
      dueDate: dueDate ?? this.dueDate,
      difficulty: difficulty ?? this.difficulty,
      intervalDays: intervalDays ?? this.intervalDays,
      repetitions: repetitions ?? this.repetitions,
      easeFactor: easeFactor ?? this.easeFactor,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }
}
