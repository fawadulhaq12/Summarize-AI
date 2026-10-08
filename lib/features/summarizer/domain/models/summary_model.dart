import 'package:flutter/material.dart';
import 'summary_source.dart';

enum SummaryType {
  simpleExplanation,
  detailedSummary,
  examNotes,
  keyConcepts,
  stepByStep,
  quickRevision,
  // Backwards compatibility aliases
  shortSummary,
  keyPoints,
  studyNotes;

  String get label {
    switch (this) {
      case SummaryType.simpleExplanation:
        return 'Simple Explanation (Plain English)';
      case SummaryType.detailedSummary:
        return 'Detailed Summary';
      case SummaryType.examNotes:
        return 'Exam-Focused Notes';
      case SummaryType.keyConcepts:
        return 'Key Concepts';
      case SummaryType.stepByStep:
        return 'Step-by-Step Explanation';
      case SummaryType.quickRevision:
        return 'Quick Revision';
      case SummaryType.shortSummary:
        return 'Executive Overview';
      case SummaryType.keyPoints:
        return 'Bullet Key Takeaways';
      case SummaryType.studyNotes:
        return 'Structured Study Guide';
    }
  }

  String get description {
    switch (this) {
      case SummaryType.simpleExplanation:
        return 'Plain English breakdown using intuitive analogies for rapid conceptual clarity.';
      case SummaryType.detailedSummary:
        return 'In-depth section-by-section breakdown covering all nuanced academic content.';
      case SummaryType.examNotes:
        return 'High-yield definitions, critical formulas, mnemonics, and potential exam questions.';
      case SummaryType.keyConcepts:
        return 'Essential terminology, core definitions, and foundational principles extracted.';
      case SummaryType.stepByStep:
        return 'Logical sequential walk-through illustrating cause-and-effect mechanisms.';
      case SummaryType.quickRevision:
        return 'Rapid review cheat sheet ideal for 5-minute pre-exam recall.';
      case SummaryType.shortSummary:
        return 'A concise overview highlighting primary themes and core insights.';
      case SummaryType.keyPoints:
        return 'Direct, actionable bullet points synthesizing essential facts.';
      case SummaryType.studyNotes:
        return 'Organized notes with headers, terminology, formula references, and review questions.';
    }
  }

  IconData get icon {
    switch (this) {
      case SummaryType.simpleExplanation:
        return Icons.lightbulb_rounded;
      case SummaryType.detailedSummary:
        return Icons.menu_book_rounded;
      case SummaryType.examNotes:
        return Icons.verified_outlined;
      case SummaryType.keyConcepts:
        return Icons.auto_awesome_rounded;
      case SummaryType.stepByStep:
        return Icons.format_list_numbered_rounded;
      case SummaryType.quickRevision:
        return Icons.flash_on_rounded;
      case SummaryType.shortSummary:
        return Icons.flash_on_rounded;
      case SummaryType.keyPoints:
        return Icons.format_list_bulleted_rounded;
      case SummaryType.studyNotes:
        return Icons.school_rounded;
    }
  }

  static List<SummaryType> get primaryFormats => [
    SummaryType.simpleExplanation,
    SummaryType.detailedSummary,
    SummaryType.examNotes,
    SummaryType.keyConcepts,
    SummaryType.stepByStep,
    SummaryType.quickRevision,
  ];
}

enum SummaryScope {
  wholeDocument,
  specificChapter,
  specificTopic,
  selectedText;

  String get label {
    switch (this) {
      case SummaryScope.wholeDocument:
        return 'Whole Document';
      case SummaryScope.specificChapter:
        return 'Specific Chapter';
      case SummaryScope.specificTopic:
        return 'Specific Topic';
      case SummaryScope.selectedText:
        return 'Selected Text';
    }
  }

  IconData get icon {
    switch (this) {
      case SummaryScope.wholeDocument:
        return Icons.auto_stories_rounded;
      case SummaryScope.specificChapter:
        return Icons.format_list_numbered_rounded;
      case SummaryScope.specificTopic:
        return Icons.topic_rounded;
      case SummaryScope.selectedText:
        return Icons.highlight_rounded;
    }
  }
}

enum StudyDifficulty {
  beginner,
  intermediate,
  advanced;

  String get label {
    switch (this) {
      case StudyDifficulty.beginner:
        return 'Beginner';
      case StudyDifficulty.intermediate:
        return 'Intermediate';
      case StudyDifficulty.advanced:
        return 'Advanced';
    }
  }

  String get description {
    switch (this) {
      case StudyDifficulty.beginner:
        return 'Plain English, intuitive analogies, simplified terminology';
      case StudyDifficulty.intermediate:
        return 'Balanced academic vocabulary, standard exam definitions';
      case StudyDifficulty.advanced:
        return 'Rigorous clinical & technical depth, nuanced formulations';
    }
  }
}

enum SummaryLength {
  short,
  medium,
  long;

  String get label {
    switch (this) {
      case SummaryLength.short:
        return 'Short (~150 words)';
      case SummaryLength.medium:
        return 'Medium (~350 words)';
      case SummaryLength.long:
        return 'Long (~700 words)';
    }
  }

  String get tag {
    switch (this) {
      case SummaryLength.short:
        return 'Short';
      case SummaryLength.medium:
        return 'Medium';
      case SummaryLength.long:
        return 'Long';
    }
  }
}

class SummaryModel {
  final String id;
  final String documentId;
  final String documentTitle;
  final SummaryType summaryType;
  final SummaryLength summaryLength;
  final String content;
  final List<String> keyPoints;
  final List<String> sourceReferences;
  final DateTime createdAt;
  final bool isSaved;
  final SummarySourceType sourceType;
  final int? wordCount;
  final StudyDifficulty difficulty;
  final SummaryScope scope;

  const SummaryModel({
    required this.id,
    required this.documentId,
    required this.documentTitle,
    required this.summaryType,
    required this.summaryLength,
    required this.content,
    required this.keyPoints,
    required this.sourceReferences,
    required this.createdAt,
    this.isSaved = false,
    this.sourceType = SummarySourceType.document,
    this.wordCount,
    this.difficulty = StudyDifficulty.intermediate,
    this.scope = SummaryScope.wholeDocument,
  });

  SummaryModel copyWith({
    String? id,
    String? documentId,
    String? documentTitle,
    SummaryType? summaryType,
    SummaryLength? summaryLength,
    String? content,
    List<String>? keyPoints,
    List<String>? sourceReferences,
    DateTime? createdAt,
    bool? isSaved,
    SummarySourceType? sourceType,
    int? wordCount,
    StudyDifficulty? difficulty,
    SummaryScope? scope,
  }) {
    return SummaryModel(
      id: id ?? this.id,
      documentId: documentId ?? this.documentId,
      documentTitle: documentTitle ?? this.documentTitle,
      summaryType: summaryType ?? this.summaryType,
      summaryLength: summaryLength ?? this.summaryLength,
      content: content ?? this.content,
      keyPoints: keyPoints ?? this.keyPoints,
      sourceReferences: sourceReferences ?? this.sourceReferences,
      createdAt: createdAt ?? this.createdAt,
      isSaved: isSaved ?? this.isSaved,
      sourceType: sourceType ?? this.sourceType,
      wordCount: wordCount ?? this.wordCount,
      difficulty: difficulty ?? this.difficulty,
      scope: scope ?? this.scope,
    );
  }
}
