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
        return 'Short';
      case SummaryLength.medium:
        return 'Medium';
      case SummaryLength.long:
        return 'Detailed';
    }
  }

  String get tag {
    switch (this) {
      case SummaryLength.short:
        return 'Short';
      case SummaryLength.medium:
        return 'Medium';
      case SummaryLength.long:
        return 'Detailed';
    }
  }
}

class DefinitionItem {
  final String term;
  final String definition;

  const DefinitionItem({
    required this.term,
    required this.definition,
  });

  factory DefinitionItem.fromJson(Map<String, dynamic> json) {
    return DefinitionItem(
      term: json['term']?.toString() ?? '',
      definition: json['definition']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'term': term,
    'definition': definition,
  };
}

class FormulaItem {
  final String formula;
  final String explanation;

  const FormulaItem({
    required this.formula,
    required this.explanation,
  });

  factory FormulaItem.fromJson(Map<String, dynamic> json) {
    return FormulaItem(
      formula: json['formula']?.toString() ?? '',
      explanation: json['explanation']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'formula': formula,
    'explanation': explanation,
  };
}

class SummaryModel {
  final String id;
  final String documentId;
  final String documentTitle;
  final SummaryType summaryType;
  final SummaryLength summaryLength;
  final String content;
  final List<String> keyPoints;
  final List<DefinitionItem> definitions;
  final List<FormulaItem> formulas;
  final List<String> examPoints;
  final String? simpleExplanation;
  final List<String> stepByStep;
  final List<String> focusAreas;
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
    this.definitions = const [],
    this.formulas = const [],
    this.examPoints = const [],
    this.simpleExplanation,
    this.stepByStep = const [],
    this.focusAreas = const [],
    required this.sourceReferences,
    required this.createdAt,
    this.isSaved = false,
    this.sourceType = SummarySourceType.document,
    this.wordCount,
    this.difficulty = StudyDifficulty.intermediate,
    this.scope = SummaryScope.wholeDocument,
  });

  String get focusTagLabel {
    if (focusAreas.isNotEmpty) {
      if (focusAreas.length == 1) {
        switch (focusAreas.first) {
          case 'key_definitions':
            return 'Key Definitions';
          case 'formulas_math':
            return 'Formulas & Math';
          case 'exam_high_yield':
            return 'Exam High-Yield';
          case 'simple_explanation':
            return 'Simple Explanation';
          case 'step_by_step':
            return 'Step-by-Step';
          default:
            return focusAreas.first;
        }
      } else {
        return '${focusAreas.length} Focus Areas';
      }
    }
    if (summaryLength == SummaryLength.long) {
      return 'Detailed Summary';
    } else if (summaryLength == SummaryLength.short) {
      return 'Quick Summary';
    }
    return 'General Summary';
  }

  SummaryModel copyWith({
    String? id,
    String? documentId,
    String? documentTitle,
    SummaryType? summaryType,
    SummaryLength? summaryLength,
    String? content,
    List<String>? keyPoints,
    List<DefinitionItem>? definitions,
    List<FormulaItem>? formulas,
    List<String>? examPoints,
    String? simpleExplanation,
    List<String>? stepByStep,
    List<String>? focusAreas,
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
      definitions: definitions ?? this.definitions,
      formulas: formulas ?? this.formulas,
      examPoints: examPoints ?? this.examPoints,
      simpleExplanation: simpleExplanation ?? this.simpleExplanation,
      stepByStep: stepByStep ?? this.stepByStep,
      focusAreas: focusAreas ?? this.focusAreas,
      sourceReferences: sourceReferences ?? this.sourceReferences,
      createdAt: createdAt ?? this.createdAt,
      isSaved: isSaved ?? this.isSaved,
      sourceType: sourceType ?? this.sourceType,
      wordCount: wordCount ?? this.wordCount,
      difficulty: difficulty ?? this.difficulty,
      scope: scope ?? this.scope,
    );
  }

  factory SummaryModel.fromJson(Map<String, dynamic> json) {
    SummaryLength parsedLength;
    final lengthStr = (json['length_mode'] ?? json['length'] ?? '').toString().toLowerCase();
    if (lengthStr == 'short' || lengthStr == 'brief' || lengthStr == 'quick') {
      parsedLength = SummaryLength.short;
    } else if (lengthStr == 'lengthy' || lengthStr == 'long' || lengthStr == 'detailed' || lengthStr == 'in-depth' || lengthStr == 'comprehensive') {
      parsedLength = SummaryLength.long;
    } else {
      parsedLength = SummaryLength.medium;
    }

    StudyDifficulty parsedDifficulty = StudyDifficulty.intermediate;
    final diffStr = (json['difficulty'] ?? '').toString().toLowerCase();
    if (diffStr == 'beginner') {
      parsedDifficulty = StudyDifficulty.beginner;
    } else if (diffStr == 'advanced') {
      parsedDifficulty = StudyDifficulty.advanced;
    }

    final rawDefs = json['definitions'];
    final List<DefinitionItem> parsedDefs = [];
    if (rawDefs is List) {
      for (final item in rawDefs) {
        if (item is Map<String, dynamic>) {
          parsedDefs.add(DefinitionItem.fromJson(item));
        } else if (item is Map) {
          parsedDefs.add(DefinitionItem.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final rawFormulas = json['formulas'];
    final List<FormulaItem> parsedFormulas = [];
    if (rawFormulas is List) {
      for (final item in rawFormulas) {
        if (item is Map<String, dynamic>) {
          parsedFormulas.add(FormulaItem.fromJson(item));
        } else if (item is Map) {
          parsedFormulas.add(FormulaItem.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final rawExam = json['exam_points'];
    final List<String> parsedExam = [];
    if (rawExam is List) {
      for (final item in rawExam) {
        parsedExam.add(item.toString());
      }
    }

    final rawStep = json['step_by_step'];
    final List<String> parsedStep = [];
    if (rawStep is List) {
      for (final item in rawStep) {
        parsedStep.add(item.toString());
      }
    }

    final rawFocus = json['focus_areas'];
    final List<String> parsedFocus = [];
    if (rawFocus is List) {
      for (final item in rawFocus) {
        parsedFocus.add(item.toString());
      }
    }

    final rawKeyPoints = json['key_points'];
    final List<String> parsedKeyPoints = [];
    if (rawKeyPoints is List) {
      for (final kp in rawKeyPoints) {
        parsedKeyPoints.add(kp.toString());
      }
    }

    final rawSources = json['source_references'];
    final List<String> parsedSources = [];
    if (rawSources is List) {
      for (final s in rawSources) {
        parsedSources.add(s.toString());
      }
    }

    DateTime parsedDate;
    final dateStr = json['created_at'];
    if (dateStr is String) {
      parsedDate = DateTime.tryParse(dateStr) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    SummarySourceType parsedSourceType;
    final srcTypeStr = (json['source_type'] ?? '').toString().toLowerCase();
    if (srcTypeStr == 'url' || srcTypeStr == 'pasted_text' || srcTypeStr == 'pastedtext') {
      parsedSourceType = SummarySourceType.pastedText;
    } else {
      parsedSourceType = SummarySourceType.document;
    }

    SummaryType parsedType = SummaryType.detailedSummary;
    final typeStr = (json['summary_type'] ?? '').toString().toLowerCase();
    for (final st in SummaryType.values) {
      if (st.name.toLowerCase() == typeStr) {
        parsedType = st;
        break;
      }
    }

    return SummaryModel(
      id: json['id']?.toString() ?? '',
      documentId: json['document_id']?.toString() ?? json['id']?.toString() ?? '',
      documentTitle: json['title']?.toString() ?? 'Study Summary',
      summaryType: parsedType,
      summaryLength: parsedLength,
      content: json['overview']?.toString() ?? json['content']?.toString() ?? '',
      keyPoints: parsedKeyPoints,
      definitions: parsedDefs,
      formulas: parsedFormulas,
      examPoints: parsedExam,
      simpleExplanation: json['simple_explanation']?.toString(),
      stepByStep: parsedStep,
      focusAreas: parsedFocus,
      sourceReferences: parsedSources,
      createdAt: parsedDate,
      isSaved: json['is_saved'] == true,
      sourceType: parsedSourceType,
      wordCount: json['word_count'] as int?,
      difficulty: parsedDifficulty,
      scope: SummaryScope.wholeDocument,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'document_id': documentId,
    'title': documentTitle,
    'content': content,
    'overview': content,
    'key_points': keyPoints,
    'definitions': definitions.map((d) => d.toJson()).toList(),
    'formulas': formulas.map((f) => f.toJson()).toList(),
    'exam_points': examPoints,
    'simple_explanation': simpleExplanation,
    'step_by_step': stepByStep,
    'focus_areas': focusAreas,
    'source_references': sourceReferences,
    'length_mode': summaryLength == SummaryLength.short
        ? 'short'
        : summaryLength == SummaryLength.long
            ? 'lengthy'
            : 'medium',
    'difficulty': difficulty.name,
    'source_type': sourceType == SummarySourceType.pastedText ? 'pasted_text' : 'document',
    'word_count': wordCount,
    'is_saved': isSaved,
    'created_at': createdAt.toIso8601String(),
  };
}
