import '../models/summary_model.dart';
import '../models/summary_source.dart';

/// Shared formatting & metadata helpers for displaying, copying, and exporting summaries.
/// Ensures Copy Summary and Download Markdown always include the exact same active sections.
class SummaryExportFormatter {
  SummaryExportFormatter._();

  /// Returns a clean human-readable source format label for metadata display.
  static String sourceDisplayLabel(
    SummaryModel summary, {
    SummarySource? source,
  }) {
    final title = summary.documentTitle.isNotEmpty
        ? summary.documentTitle
        : (source?.title ?? '');
    final lower = (source?.fileName ?? source?.title ?? title).toLowerCase();

    if (source?.documentType != null &&
        summary.sourceType == SummarySourceType.document) {
      return source!.documentType!.label;
    }

    if (lower.endsWith('.pptx') || lower.endsWith('.ppt')) return 'PPTX';
    if (lower.endsWith('.pdf')) return 'PDF';
    if (lower.endsWith('.docx') || lower.endsWith('.doc')) return 'DOCX';
    if (lower.endsWith('.txt')) return 'TXT';
    if (lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        (source?.webUrl != null && source!.webUrl!.isNotEmpty)) {
      return 'Web Link';
    }
    if (summary.sourceType == SummarySourceType.pastedText) {
      return 'Pasted Text';
    }
    return 'Document';
  }

  /// Estimates reading time in minutes from all displayed readable sections.
  static int estimateReadingMinutes(SummaryModel summary) {
    final buffer = StringBuffer()
      ..write(summary.content)
      ..write(' ');
    for (final kp in summary.keyPoints) {
      buffer
        ..write(kp)
        ..write(' ');
    }
    if (summary.focusAreas.contains('key_definitions')) {
      for (final d in summary.definitions) {
        buffer
          ..write(d.term)
          ..write(' ')
          ..write(d.definition)
          ..write(' ');
      }
    }
    if (summary.focusAreas.contains('formulas_math')) {
      for (final f in summary.formulas) {
        buffer
          ..write(f.formula)
          ..write(' ')
          ..write(f.explanation)
          ..write(' ');
      }
    }
    if (summary.focusAreas.contains('exam_high_yield')) {
      for (final e in summary.examPoints) {
        buffer
          ..write(e)
          ..write(' ');
      }
    }
    if (summary.focusAreas.contains('simple_explanation') &&
        summary.simpleExplanation != null) {
      buffer
        ..write(summary.simpleExplanation!)
        ..write(' ');
    }
    if (summary.focusAreas.contains('step_by_step')) {
      for (final s in summary.stepByStep) {
        buffer
          ..write(s)
          ..write(' ');
      }
    }

    final words = buffer
        .toString()
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    return (words / 180).ceil().clamp(1, 120);
  }

  /// Formats the complete displayed summary as clean plain text for clipboard copy.
  static String toPlainText(SummaryModel summary, {SummarySource? source}) {
    final title = summary.documentTitle.trim().isNotEmpty
        ? summary.documentTitle.trim()
        : (source?.title ?? 'Study Material');
    final sourceLabel = sourceDisplayLabel(summary, source: source);
    final readMinutes = estimateReadingMinutes(summary);

    final sections = <String>[
      title,
      '$sourceLabel · ${summary.summaryLength.label} Summary · $readMinutes min read · ${summary.difficulty.label}',
    ];

    if (summary.content.trim().isNotEmpty) {
      sections.add('OVERVIEW\n${summary.content.trim()}');
    }

    if (summary.keyPoints.isNotEmpty) {
      final numbered = summary.keyPoints
          .asMap()
          .entries
          .map((e) => '${e.key + 1}. ${e.value.trim()}')
          .join('\n');
      sections.add('CORE TAKEAWAYS & FINDINGS\n$numbered');
    }

    if (summary.focusAreas.contains('key_definitions') &&
        summary.definitions.isNotEmpty) {
      final defs = summary.definitions
          .map((d) => '• ${d.term.trim()}: ${d.definition.trim()}')
          .join('\n');
      sections.add('KEY DEFINITIONS & VOCABULARY\n$defs');
    }

    if (summary.focusAreas.contains('formulas_math') &&
        summary.formulas.isNotEmpty) {
      final forms = summary.formulas
          .map((f) {
            final exp = f.explanation.trim();
            return exp.isNotEmpty
                ? '• ${f.formula.trim()}\n  $exp'
                : '• ${f.formula.trim()}';
          })
          .join('\n');
      sections.add('FORMULAS & MATH\n$forms');
    }

    if (summary.focusAreas.contains('exam_high_yield') &&
        summary.examPoints.isNotEmpty) {
      final exam = summary.examPoints.map((p) => '• ${p.trim()}').join('\n');
      sections.add('EXAM HIGH-YIELD POINTS\n$exam');
    }

    if (summary.focusAreas.contains('simple_explanation') &&
        summary.simpleExplanation != null &&
        summary.simpleExplanation!.trim().isNotEmpty) {
      sections.add(
        'SIMPLE EXPLANATION (PLAIN ENGLISH)\n${summary.simpleExplanation!.trim()}',
      );
    }

    if (summary.focusAreas.contains('step_by_step') &&
        summary.stepByStep.isNotEmpty) {
      final steps = summary.stepByStep
          .asMap()
          .entries
          .map((e) => '${e.key + 1}. ${e.value.trim()}')
          .join('\n');
      sections.add('STEP-BY-STEP EXPLANATION\n$steps');
    }

    if (summary.sourceReferences.isNotEmpty) {
      final refs = summary.sourceReferences
          .map((r) => '• ${r.trim()}')
          .join('\n');
      sections.add('DOCUMENT SOURCE REFERENCES\n$refs');
    }

    return sections.join('\n\n');
  }

  /// Formats the complete displayed summary as a readable Markdown document.
  static String toMarkdown(SummaryModel summary, {SummarySource? source}) {
    final title = summary.documentTitle.trim().isNotEmpty
        ? summary.documentTitle.trim()
        : (source?.title ?? 'Study Material');
    final sourceLabel = sourceDisplayLabel(summary, source: source);
    final readMinutes = estimateReadingMinutes(summary);

    final sections = <String>[
      '# $title',
      '**Source:** $sourceLabel | **Length:** ${summary.summaryLength.label} | **Reading Time:** $readMinutes min read | **Difficulty:** ${summary.difficulty.label}',
    ];

    if (summary.content.trim().isNotEmpty) {
      sections.add('## Overview\n\n${summary.content.trim()}');
    }

    if (summary.keyPoints.isNotEmpty) {
      final numbered = summary.keyPoints
          .asMap()
          .entries
          .map((e) => '${e.key + 1}. ${e.value.trim()}')
          .join('\n');
      sections.add('## Core Takeaways & Findings\n\n$numbered');
    }

    if (summary.focusAreas.contains('key_definitions') &&
        summary.definitions.isNotEmpty) {
      final defs = summary.definitions
          .map((d) => '- **${d.term.trim()}**: ${d.definition.trim()}')
          .join('\n');
      sections.add('## Key Definitions & Vocabulary\n\n$defs');
    }

    if (summary.focusAreas.contains('formulas_math') &&
        summary.formulas.isNotEmpty) {
      final forms = summary.formulas
          .map((f) {
            final exp = f.explanation.trim();
            return exp.isNotEmpty
                ? '- `${f.formula.trim()}`\n  $exp'
                : '- `${f.formula.trim()}`';
          })
          .join('\n');
      sections.add('## Formulas & Math\n\n$forms');
    }

    if (summary.focusAreas.contains('exam_high_yield') &&
        summary.examPoints.isNotEmpty) {
      final exam = summary.examPoints.map((p) => '- ${p.trim()}').join('\n');
      sections.add('## Exam High-Yield Points\n\n$exam');
    }

    if (summary.focusAreas.contains('simple_explanation') &&
        summary.simpleExplanation != null &&
        summary.simpleExplanation!.trim().isNotEmpty) {
      sections.add(
        '## Simple Explanation (Plain English)\n\n${summary.simpleExplanation!.trim()}',
      );
    }

    if (summary.focusAreas.contains('step_by_step') &&
        summary.stepByStep.isNotEmpty) {
      final steps = summary.stepByStep
          .asMap()
          .entries
          .map((e) => '${e.key + 1}. ${e.value.trim()}')
          .join('\n');
      sections.add('## Step-by-Step Explanation\n\n$steps');
    }

    if (summary.sourceReferences.isNotEmpty) {
      final refs = summary.sourceReferences
          .map((r) => '- ${r.trim()}')
          .join('\n');
      sections.add('## Document Source References\n\n$refs');
    }

    return '${sections.join('\n\n')}\n';
  }

  /// Produces a safe, meaningful filename derived from the document title.
  static String buildSanitizedFilename(
    String documentTitle, {
    String extension = 'md',
  }) {
    var base = documentTitle.trim();
    // Remove common document extensions to avoid double extensions like lecture.pdf.md
    base = base.replaceFirst(
      RegExp(r'\.(pdf|pptx?|docx?|txt|md)$', caseSensitive: false),
      '',
    );
    // Replace Windows/POSIX/URL illegal characters and control chars
    base = base.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]+'), '_');
    // Collapse spaces and repeated underscores/hyphens cleanly
    base = base.replaceAll(RegExp(r'\s+'), '_');
    base = base.replaceAll(RegExp(r'_+'), '_');
    base = base.replaceAll(RegExp(r'^[_\.]+|[_\.]+$'), '');

    if (base.isEmpty) {
      base = 'study_summary';
    }
    if (base.length > 64) {
      base = base.substring(0, 64).replaceAll(RegExp(r'_+$'), '');
    }
    if (!base.toLowerCase().endsWith('_summary')) {
      base = '${base}_summary';
    }
    final cleanExt = extension.replaceAll('.', '').trim().toLowerCase();
    return '$base.$cleanExt';
  }
}
