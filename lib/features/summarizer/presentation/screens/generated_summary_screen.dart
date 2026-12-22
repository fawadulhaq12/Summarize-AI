import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../../domain/utils/summary_export_formatter.dart';
import '../providers/summary_provider.dart';

class GeneratedSummaryScreen extends ConsumerStatefulWidget {
  final String documentId;
  final SummarySource? initialSource;

  const GeneratedSummaryScreen({
    super.key,
    required this.documentId,
    this.initialSource,
  });

  @override
  ConsumerState<GeneratedSummaryScreen> createState() =>
      _GeneratedSummaryScreenState();
}

class _GeneratedSummaryScreenState
    extends ConsumerState<GeneratedSummaryScreen> {
  bool _isExporting = false;
  bool _isRegenerating = false;
  String? _regeneratedSummaryId;

  Future<void> _regenerate(SummaryModel summary, SummarySource? source) async {
    if (_isRegenerating ||
        ref.read(summaryGenerationNotifierProvider).isLoading) {
      return;
    }
    setState(() => _isRegenerating = true);
    final result = await ref
        .read(summaryGenerationNotifierProvider.notifier)
        .generate(
          documentId: summary.sourceType == SummarySourceType.document
              ? summary.documentId
              : summary.id,
          documentTitle: source?.title ?? summary.documentTitle,
          type: summary.summaryType,
          length: summary.summaryLength,
          difficulty: summary.difficulty,
          scope: summary.scope,
          sourceType: summary.sourceType,
          // The persisted summary points to the full original source, including
          // pasted text. Reusing it also keeps the original document association.
          rawText: summary.documentId.isEmpty ? source?.rawText : null,
          fileBytes: null,
          fileName: source?.fileName,
          webUrl: summary.documentId.isEmpty ? source?.webUrl : null,
          focusOptions: summary.focusAreas,
        );
    if (!mounted) return;
    if (result != null && source != null) {
      ref
          .read(summarySourceRegistryProvider.notifier)
          .register(source, summaryId: result.id);
    }
    setState(() {
      _isRegenerating = false;
      _regeneratedSummaryId = result?.id ?? _regeneratedSummaryId;
    });
    if (result == null) {
      context.showSnackBar(
        ref.read(summaryGenerationNotifierProvider).error ??
            'Unable to regenerate the summary. Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _handleToggleSave(SummaryModel summary) async {
    try {
      final newSaved = await ref
          .read(summaryGenerationNotifierProvider.notifier)
          .toggleSave(fallbackSummary: summary);
      if (!mounted) return;
      context.showSnackBar(
        newSaved
            ? 'Summary saved to library collection.'
            : 'Summary removed from saved.',
      );
    } catch (e) {
      if (!mounted) return;
      context.showSnackBar(
        e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
        isError: true,
      );
    }
  }

  Future<void> _handleCopySummary(
    SummaryModel summary,
    SummarySource? source,
  ) async {
    final fullText = SummaryExportFormatter.toPlainText(
      summary,
      source: source,
    );
    try {
      await Clipboard.setData(ClipboardData(text: fullText));
      if (!mounted) return;
      context.showSnackBar('Summary copied to clipboard.', tone: FeedbackTone.success);
    } catch (_) {
      if (!mounted) return;
      context.showSnackBar(
        'Unable to copy summary to clipboard.',
        isError: true,
      );
    }
  }

  Future<void> _handleDownloadMarkdown(
    SummaryModel summary,
    SummarySource? source,
  ) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final markdown = SummaryExportFormatter.toMarkdown(
        summary,
        source: source,
      );
      final title = summary.documentTitle.isNotEmpty
          ? summary.documentTitle
          : (source?.title ?? 'Study Material');
      final fileName = SummaryExportFormatter.buildSanitizedFilename(title);

      final result = await ref
          .read(summaryExportServiceProvider)
          .exportMarkdown(content: markdown, fileName: fileName);

      if (!mounted) return;
      if (result.isCancelled) {
        return;
      }
      if (result.isSuccess) {
        context.showSnackBar('Exported ${result.fileName ?? fileName}', tone: FeedbackTone.success);
      } else {
        context.showSnackBar(
          result.errorMessage ?? 'Unable to export summary file.',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  void _openPlanner(SummaryModel summary) {
    if (summary.documentId.isEmpty) {
      context.showSnackBar(
        'The original material is unavailable. Reopen it to continue.',
        isError: true,
      );
      return;
    }
    context.pushNamed(
      RouteNames.studyPlanSetup,
      queryParameters: {
        'id': summary.documentId,
        'summaryId': summary.id,
        'step': '1',
      },
      extra: {
        'id': summary.documentId,
        'step': 1,
        'title': summary.documentTitle,
      },
    );
  }

  void _convertTasks(SummaryModel summary) {
    context.pushNamed(
      RouteNames.actionItems,
      pathParameters: {'id': summary.documentId},
      extra: {
        'title': summary.documentTitle,
        'keyPoints': summary.keyPoints,
        'content': summary.content,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final accent = colors.primaryDarkAccent;
    final state = ref.watch(summaryGenerationNotifierProvider);
    final id = _regeneratedSummaryId ?? widget.documentId;
    final active = state.summary;
    final matching =
        active != null && (active.id == id || active.documentId == id)
        ? active
        : null;
    final persisted = matching == null
        ? ref.watch(documentSummaryProvider(id))
        : null;
    final summary = matching ?? persisted?.valueOrNull;
    final source =
        widget.initialSource ??
        ref.watch(summarySourceRegistryProvider)[id] ??
        (summary != null &&
                summary.sourceType == SummarySourceType.document &&
                summary.documentId.isNotEmpty
            ? (ref
                          .watch(documentDetailsProvider(summary.documentId))
                          .valueOrNull ==
                      null
                  ? null
                  : SummarySource.fromDocument(
                      ref
                          .watch(documentDetailsProvider(summary.documentId))
                          .valueOrNull!,
                    ))
            : null);
    final loading = _isRegenerating || (persisted?.isLoading ?? false);
    return AppScaffold(
      backgroundColor: colors.surface,
      appBar: AppTransparentAppBar(
        title: 'Summary',
        iconColor: accent,
        fallbackRouteName: RouteNames.documents,
        actions: [
          IconButton(
            tooltip: 'Copy Summary',
            color: accent,
            icon: const Icon(Icons.copy_outlined),
            onPressed: summary == null || loading
                ? null
                : () => _handleCopySummary(summary, source),
          ),
          IconButton(
            tooltip: 'Download Markdown',
            color: accent,
            icon: const Icon(Icons.download_outlined),
            onPressed: summary == null || loading || _isExporting
                ? null
                : () => _handleDownloadMarkdown(summary, source),
          ),
        ],
      ),
      bottomNavigationBar: summary == null || loading
          ? null
          : Container(
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: AppButton(
                    label: 'Create study plan',
                    icon: Icons.calendar_today_outlined,
                    height: 50,
                    backgroundColor: accent,
                    textColor: colors.isDark
                        ? Theme.of(context).colorScheme.onPrimary
                        : Colors.white,
                    onPressed: () => _openPlanner(summary),
                  ),
                ),
              ),
            ),
      body: loading
          ? const Center(child: AppLoading(message: 'Preparing your summary…'))
          : persisted?.hasError == true
          ? AppErrorView(
              message: persisted!.error.toString().replaceFirst(
                RegExp(r'^Exception:\s*'),
                '',
              ),
              onRetry: () => ref.invalidate(documentSummaryProvider(id)),
            )
          : summary == null
          ? AppEmptyState(
              icon: Icons.article_outlined,
              title: 'No Summary Generated',
              message:
                  'Configure your summary options to generate AI insights.',
              actionLabel: 'Configure Summary',
              actionWidth: 224,
              onAction: () => context.pushNamed(
                RouteNames.summaryOptions,
                pathParameters: {'id': source?.id ?? widget.documentId},
                extra: source,
              ),
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.description_outlined,
                            color: accent,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '${source?.fileName ?? source?.title ?? (summary.sourceType == SummarySourceType.pastedText ? 'Pasted text' : 'Original document')} · ${SummaryExportFormatter.sourceDisplayLabel(summary, source: source)}',
                              style: type.bodyMedium?.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        summary.documentTitle,
                        style: type.headlineLarge?.copyWith(
                          fontSize: 32,
                          height: 1.12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${summary.summaryLength.label} · ${summary.difficulty.label}',
                        style: type.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Divider(color: colors.border),
                      _section('Overview', [_readingText(summary.content)]),
                      if (summary.keyPoints.isNotEmpty)
                        _section('Key points', [
                          for (final point in summary.keyPoints) _bullet(point),
                        ]),
                      if (summary.focusAreas.contains('key_definitions'))
                        _section('Key definitions', [
                          if (summary.definitions.isEmpty)
                            _readingText(
                              'No distinct definitions found in the source material.',
                            ),
                          for (final item in summary.definitions) ...[
                            _readingText(item.term, bold: true),
                            _readingText(item.definition),
                          ],
                        ]),
                      if (summary.focusAreas.contains('formulas_math'))
                        _section('Formulas & math', [
                          if (summary.formulas.isEmpty)
                            _readingText(
                              'No mathematical formulas found in the source material.',
                            ),
                          for (final item in summary.formulas) ...[
                            _readingText(item.formula, bold: true),
                            _readingText(item.explanation),
                          ],
                        ]),
                      if (summary.focusAreas.contains('exam_high_yield') &&
                          summary.examPoints.isNotEmpty)
                        _section('Exam key points', [
                          for (final point in summary.examPoints)
                            _bullet(point),
                        ]),
                      if (summary.focusAreas.contains('simple_explanation') &&
                          (summary.simpleExplanation?.trim().isNotEmpty ??
                              false))
                        _section('Simple explanation', [
                          _readingText(summary.simpleExplanation!),
                        ]),
                      if (summary.focusAreas.contains('step_by_step') &&
                          summary.stepByStep.isNotEmpty)
                        _section('Step-by-step explanation', [
                          for (final (i, step) in summary.stepByStep.indexed)
                            _bullet(step, number: i + 1),
                        ]),
                      if (summary.sourceReferences.isNotEmpty)
                        _section('Source references', [
                          for (final reference in summary.sourceReferences)
                            _readingText(reference),
                        ]),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Tooltip(
                            message: summary.isSaved
                                ? 'Remove from Saved'
                                : 'Save Summary',
                            child: TextButton(
                              onPressed: state.isSaving
                                  ? null
                                  : () => _handleToggleSave(summary),
                              child: Text(
                                summary.isSaved ? 'Saved' : 'Save Summary',
                              ),
                            ),
                          ),
                          if (summary.keyPoints.isNotEmpty)
                            TextButton(
                              onPressed: () async {
                                try {
                                  await Clipboard.setData(
                                    ClipboardData(
                                      text: summary.keyPoints
                                          .asMap()
                                          .entries
                                          .map(
                                            (entry) =>
                                                '${entry.key + 1}. ${entry.value}',
                                          )
                                          .join('\n'),
                                    ),
                                  );
                                  if (context.mounted) {
                                    context.showSnackBar(
                                      'Key takeaways copied to clipboard.',
                                    );
                                  }
                                } catch (_) {
                                  if (context.mounted) {
                                    context.showSnackBar(
                                      'Unable to copy key takeaways.',
                                      isError: true,
                                    );
                                  }
                                }
                              },
                              child: const Text('Copy Key Points'),
                            ),
                          TextButton(
                            onPressed: state.isLoading
                                ? null
                                : () => _regenerate(summary, source),
                            child: const Text('Regenerate'),
                          ),
                          TextButton(
                            onPressed: () => _convertTasks(summary),
                            child: const Text('Convert to Tasks'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _section(String title, List<Widget> content) {
    final color = AppColors.of(context).primaryDarkAccent;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppTypography.of(context).headlineMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 9),
          for (final item in content)
            Padding(padding: const EdgeInsets.only(bottom: 7), child: item),
        ],
      ),
    );
  }

  Widget _bullet(String text, {int? number}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 25,
        child: Text(
          number == null ? '•' : '$number.',
          style: AppTypography.of(
            context,
          ).bodyLarge?.copyWith(color: AppColors.of(context).primaryDarkAccent),
        ),
      ),
      Expanded(child: _readingText(text)),
    ],
  );

  Widget _readingText(String text, {bool bold = false}) {
    final style = AppTypography.of(context).bodyLarge?.copyWith(
      fontSize: 16,
      height: 1.5,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    );
    final lines = text.trim().split('\n');
    final blocks = <Widget>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        blocks.add(const SizedBox(height: 8));
        continue;
      }
      if (line.contains('|') &&
          i + 1 < lines.length &&
          RegExp(
            r'^\s*\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?\s*$',
          ).hasMatch(lines[i + 1])) {
        List<String> cells(String row) => row
            .trim()
            .replaceFirst(RegExp(r'^\|'), '')
            .replaceFirst(RegExp(r'\|$'), '')
            .split('|')
            .map((value) => value.trim())
            .toList();
        final rows = <List<String>>[cells(line)];
        i++;
        while (i + 1 < lines.length && lines[i + 1].contains('|')) {
          final next = cells(lines[i + 1]);
          if (next.length != rows.first.length) break;
          rows.add(next);
          i++;
        }
        blocks.add(
          Table(
            border: TableBorder.all(color: AppColors.of(context).border),
            children: [
              for (final (index, row) in rows.indexed)
                TableRow(
                  children: [
                    for (final value in row)
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: _readingText(value, bold: index == 0),
                      ),
                  ],
                ),
            ],
          ),
        );
        continue;
      }
      final listItem = RegExp(
        r'^(?:([-*+])|(\d+)[.)])\s+(.+)$',
      ).firstMatch(line);
      if (listItem != null) {
        blocks.add(
          _bullet(
            listItem.group(3)!,
            number: int.tryParse(listItem.group(2) ?? ''),
          ),
        );
        continue;
      }
      blocks.add(
        _readingLine(
          line,
          style,
          bold: bold || RegExp(r'^#{1,6}\s+').hasMatch(line),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
  }

  Widget _readingLine(String line, TextStyle? style, {required bool bold}) {
    return SelectableText.rich(
      TextSpan(
        style: bold ? style?.copyWith(fontWeight: FontWeight.w700) : style,
        children: [
          for (final match in RegExp(
            r'`[^`]+`|\*\*[^*]+\*\*|\*[^*]+\*|[^*`]+|[*`]',
          ).allMatches(line.replaceFirst(RegExp(r'^#{1,6}\s+'), '')))
            TextSpan(
              text:
                  match[0]!.startsWith('`') &&
                      match[0]!.endsWith('`') &&
                      match[0]!.length > 2
                  ? match[0]!.substring(1, match[0]!.length - 1)
                  : match[0]!.startsWith('**') && match[0]!.endsWith('**')
                  ? match[0]!.substring(2, match[0]!.length - 2)
                  : match[0]!.length > 2 &&
                        match[0]!.startsWith('*') &&
                        match[0]!.endsWith('*')
                  ? match[0]!.substring(1, match[0]!.length - 1)
                  : match[0],
              style: match[0]!.startsWith('**')
                  ? const TextStyle(fontWeight: FontWeight.w700)
                  : match[0]!.startsWith('*') && match[0]!.length > 2
                  ? const TextStyle(fontStyle: FontStyle.italic)
                  : null,
            ),
        ],
      ),
    );
  }
}
