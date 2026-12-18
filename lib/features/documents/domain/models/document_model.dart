import 'package:flutter/material.dart';

enum DocumentType {
  pdf,
  docx,
  pptx,
  txt;

  String get label {
    switch (this) {
      case DocumentType.pdf:
        return 'PDF';
      case DocumentType.docx:
        return 'DOCX';
      case DocumentType.pptx:
        return 'PPTX';
      case DocumentType.txt:
        return 'TXT';
    }
  }

  Color get color {
    switch (this) {
      case DocumentType.pdf:
        return const Color(0xFFEF4444);
      case DocumentType.docx:
        return const Color(0xFF0284C7);
      case DocumentType.pptx:
        return const Color(0xFFD97706);
      case DocumentType.txt:
        return const Color(0xFF16A34A);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case DocumentType.pdf:
        return const Color(0xFFFEE2E2);
      case DocumentType.docx:
        return const Color(0xFFE0F2FE);
      case DocumentType.pptx:
        return const Color(0xFFFEF3C7);
      case DocumentType.txt:
        return const Color(0xFFDCFCE7);
    }
  }

  IconData get icon {
    switch (this) {
      case DocumentType.pdf:
        return Icons.picture_as_pdf_rounded;
      case DocumentType.docx:
        return Icons.description_rounded;
      case DocumentType.pptx:
        return Icons.slideshow_rounded;
      case DocumentType.txt:
        return Icons.text_snippet_rounded;
    }
  }
}

enum DocumentStatus {
  pending,
  uploading,
  extracting,
  indexing,
  ready,
  failed,
  cancelled;

  String get label {
    switch (this) {
      case DocumentStatus.pending:
        return 'Pending';
      case DocumentStatus.uploading:
        return 'Uploading';
      case DocumentStatus.extracting:
        return 'Extracting Content';
      case DocumentStatus.indexing:
        return 'Indexing AI';
      case DocumentStatus.ready:
        return 'Ready';
      case DocumentStatus.failed:
        return 'Failed';
      case DocumentStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color get color {
    switch (this) {
      case DocumentStatus.pending:
        return const Color(0xFF64748B);
      case DocumentStatus.uploading:
      case DocumentStatus.extracting:
      case DocumentStatus.indexing:
        return const Color(0xFF3B82F6);
      case DocumentStatus.ready:
        return const Color(0xFF10B981);
      case DocumentStatus.failed:
        return const Color(0xFFEF4444);
      case DocumentStatus.cancelled:
        return const Color(0xFF94A3B8);
    }
  }

  bool get isProcessing =>
      this == DocumentStatus.uploading ||
      this == DocumentStatus.extracting ||
      this == DocumentStatus.indexing ||
      this == DocumentStatus.pending;
}

class DocumentModel {
  final String id;
  final String title;
  final DocumentType type;
  final int sizeBytes;
  final DateTime createdAt;
  final int? pageCount;
  final DocumentStatus status;
  final String? filePath;
  final String? extractedText;
  final String? summaryId;
  final String? errorMessage;
  final bool isDemo;
  final bool dateAvailable;
  final String? actualFormat;
  final bool sourceOnly;
  final List<SavedLearningMaterial> materials;

  const DocumentModel({
    required this.id,
    required this.title,
    required this.type,
    required this.sizeBytes,
    required this.createdAt,
    this.pageCount,
    this.status = DocumentStatus.ready,
    this.filePath,
    this.extractedText,
    this.summaryId,
    this.errorMessage,
    this.isDemo = true,
    this.dateAvailable = true,
    this.actualFormat,
    this.sourceOnly = false,
    this.materials = const [],
  });

  String get formattedSize {
    if (!isDemo && sizeBytes <= 0) return 'Size unavailable';
    if (sizeBytes < 1024) {
      return '$sizeBytes B';
    } else if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    } else {
      return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
  }

  String get formattedDate {
    if (!dateAvailable) return 'Date unavailable';
    final now = DateTime.now();
    final difference = now.difference(createdAt);

    if (difference.inMinutes < 60) {
      final mins = difference.inMinutes.clamp(1, 60);
      return '$mins mins ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hours ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${createdAt.year}-${createdAt.month.toString().padLeft(2, '0')}-${createdAt.day.toString().padLeft(2, '0')}';
    }
  }

  String get formatLabel => actualFormat ?? type.label;

  DocumentModel copyWith({
    String? id,
    String? title,
    DocumentType? type,
    int? sizeBytes,
    DateTime? createdAt,
    int? pageCount,
    DocumentStatus? status,
    String? filePath,
    String? extractedText,
    String? summaryId,
    String? errorMessage,
    bool? isDemo,
  }) {
    return DocumentModel(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      createdAt: createdAt ?? this.createdAt,
      pageCount: pageCount ?? this.pageCount,
      status: status ?? this.status,
      filePath: filePath ?? this.filePath,
      extractedText: extractedText ?? this.extractedText,
      summaryId: summaryId ?? this.summaryId,
      errorMessage: errorMessage ?? this.errorMessage,
      isDemo: isDemo ?? this.isDemo,
      dateAvailable: dateAvailable,
      actualFormat: actualFormat,
      sourceOnly: sourceOnly,
      materials: materials,
    );
  }
}

class SavedLearningMaterial {
  const SavedLearningMaterial({required this.id, required this.title, required this.mode, this.planId, this.at});
  final String id;
  final String title;
  final String mode;
  final String? planId;
  final DateTime? at;
  String get label => switch (mode) {
    'quiz' => 'Quiz', 'flashcards' => 'Flashcards', 'summary' => 'Summary', 'keyPoints' => 'Key Points', _ => mode,
  };
}
