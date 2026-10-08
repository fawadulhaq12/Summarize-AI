import 'package:flutter/material.dart';

enum ConceptImportance {
  high,
  medium,
  low;

  String get label {
    switch (this) {
      case ConceptImportance.high:
        return 'High Priority';
      case ConceptImportance.medium:
        return 'Medium Priority';
      case ConceptImportance.low:
        return 'Foundational';
    }
  }

  Color get color {
    switch (this) {
      case ConceptImportance.high:
        return const Color(0xFFEF4444);
      case ConceptImportance.medium:
        return const Color(0xFFF59E0B);
      case ConceptImportance.low:
        return const Color(0xFF3B82F6);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case ConceptImportance.high:
        return const Color(0xFFFEE2E2);
      case ConceptImportance.medium:
        return const Color(0xFFFEF3C7);
      case ConceptImportance.low:
        return const Color(0xFFEFF6FF);
    }
  }
}

class ConceptModel {
  final String id;
  final String documentId;
  final String title;
  final String explanation;
  final ConceptImportance importance;
  final int? sourcePage;
  final String? category;
  final bool isExpanded;

  const ConceptModel({
    required this.id,
    required this.documentId,
    required this.title,
    required this.explanation,
    required this.importance,
    this.sourcePage,
    this.category,
    this.isExpanded = false,
  });

  ConceptModel copyWith({
    String? id,
    String? documentId,
    String? title,
    String? explanation,
    ConceptImportance? importance,
    int? sourcePage,
    String? category,
    bool? isExpanded,
  }) {
    return ConceptModel(
      id: id ?? this.id,
      documentId: documentId ?? this.documentId,
      title: title ?? this.title,
      explanation: explanation ?? this.explanation,
      importance: importance ?? this.importance,
      sourcePage: sourcePage ?? this.sourcePage,
      category: category ?? this.category,
      isExpanded: isExpanded ?? this.isExpanded,
    );
  }
}
