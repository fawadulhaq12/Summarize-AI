import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../documents/domain/models/document_model.dart';

enum SummarySourceType {
  document,
  pastedText;

  String get label =>
      this == SummarySourceType.document ? 'Document' : 'Pasted Text';
  IconData get icon => this == SummarySourceType.document
      ? Icons.description_rounded
      : Icons.notes_rounded;
}

/// Unified source representation for both uploaded documents and direct pasted notes.
class SummarySource {
  final String id;
  final SummarySourceType type;
  final String title;
  final String? rawText;
  final int characterCount;
  final int wordCount;
  final DocumentType? documentType;
  final int? pageCount;
  final String? formattedSize;
  final DateTime createdAt;
  final Uint8List? fileBytes;
  final String? fileName;
  final String? webUrl;

  const SummarySource({
    required this.id,
    required this.type,
    required this.title,
    this.rawText,
    required this.characterCount,
    required this.wordCount,
    this.documentType,
    this.pageCount,
    this.formattedSize,
    required this.createdAt,
    this.fileBytes,
    this.fileName,
    this.webUrl,
  });

  bool get isPastedText => type == SummarySourceType.pastedText;
  bool get isDocument => type == SummarySourceType.document;

  /// Construct from a direct user text paste
  factory SummarySource.fromPastedText({
    required String id,
    required String text,
    DateTime? createdAt,
  }) {
    final trimmed = text.trim();
    final words = trimmed.isEmpty ? 0 : trimmed.split(RegExp(r'\s+')).length;
    final chars = trimmed.length;

    // Generate a contextual, readable title from the first line or first few words
    String generatedTitle;
    final lines = trimmed
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.isNotEmpty && lines.first.length <= 48) {
      generatedTitle = lines.first.trim();
    } else if (lines.isNotEmpty) {
      final wordsInLine = lines.first.split(' ');
      generatedTitle = wordsInLine.take(6).join(' ');
      if (wordsInLine.length > 6) generatedTitle += '...';
    } else {
      generatedTitle = 'Pasted Notes';
    }

    return SummarySource(
      id: id,
      type: SummarySourceType.pastedText,
      title: generatedTitle,
      rawText: trimmed,
      characterCount: chars,
      wordCount: words,
      documentType: null,
      pageCount: null,
      formattedSize: '${(chars / 1024).toStringAsFixed(1)} KB',
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  /// Construct from an existing DocumentModel
  factory SummarySource.fromDocument(DocumentModel document) {
    final extractedText = document.extractedText;
    final hasText = extractedText != null && extractedText.trim().isNotEmpty;
    final wordCount = hasText
        ? extractedText.trim().split(RegExp(r'\s+')).length
        : ((document.pageCount ?? 1) * 350);
    final charCount = hasText
        ? extractedText.length
        : ((document.pageCount ?? 1) * 1800);

    return SummarySource(
      id: document.id,
      type: SummarySourceType.document,
      title: document.title,
      rawText: extractedText,
      characterCount: charCount,
      wordCount: wordCount,
      documentType: document.type,
      pageCount: document.pageCount,
      formattedSize: document.formattedSize,
      createdAt: document.createdAt,
    );
  }

  SummarySource copyWith({
    String? id,
    SummarySourceType? type,
    String? title,
    String? rawText,
    int? characterCount,
    int? wordCount,
    DocumentType? documentType,
    int? pageCount,
    String? formattedSize,
    DateTime? createdAt,
    Uint8List? fileBytes,
    String? fileName,
    String? webUrl,
  }) {
    return SummarySource(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      rawText: rawText ?? this.rawText,
      characterCount: characterCount ?? this.characterCount,
      wordCount: wordCount ?? this.wordCount,
      documentType: documentType ?? this.documentType,
      pageCount: pageCount ?? this.pageCount,
      formattedSize: formattedSize ?? this.formattedSize,
      createdAt: createdAt ?? this.createdAt,
      fileBytes: fileBytes ?? this.fileBytes,
      fileName: fileName ?? this.fileName,
      webUrl: webUrl ?? this.webUrl,
    );
  }
}
