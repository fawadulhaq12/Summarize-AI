import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../providers/summary_provider.dart';
import '../widgets/summary_action_card.dart';

class GeneratedSummaryScreen extends ConsumerWidget {
  final String documentId;
  final SummarySource? initialSource;

  const GeneratedSummaryScreen({
    super.key,
    required this.documentId,
    this.initialSource,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docAsync = ref.watch(documentDetailsProvider(documentId));
    final genState = ref.watch(summaryGenerationNotifierProvider);
    final selectedType = ref.watch(selectedSummaryTypeProvider);
    final selectedLength = ref.watch(selectedSummaryLengthProvider);

    // Resolve source
    SummarySource? source = initialSource;
    source ??= ref.watch(currentSummarySourceProvider);
    if (source != null && source.id != documentId) {
      source = null;
    }
    source ??= ref.watch(summarySourceRegistryProvider)[documentId];

    final isPasted = documentId.startsWith('text-');
    if (source == null && isPasted) {
      source = SummarySource.fromPastedText(
        id: documentId,
        text: 'Pasted study notes',
      );
    } else if (source == null && docAsync.value != null) {
      source = SummarySource.fromDocument(docAsync.value!);
    }

    final summary = genState.summary;

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppTransparentAppBar(
        title: 'Generated Summary',
        fallbackRouteName: RouteNames.documents,
        actions: [
          if (summary != null) ...[
            IconButton(
              icon: Icon(
                summary.isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                color: summary.isSaved ? AppColors.primary : null,
              ),
              tooltip: summary.isSaved ? 'Remove from Saved' : 'Save Summary',
              onPressed: () {
                ref
                    .read(summaryGenerationNotifierProvider.notifier)
                    .toggleSave();
                context.showSnackBar(
                  summary.isSaved
                      ? 'Summary removed from saved.'
                      : 'Summary saved to library collection.',
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.copy_rounded),
              tooltip: 'Copy Summary',
              onPressed: () {
                final defsPart = summary.definitions.isNotEmpty
                    ? '\n\nKey Definitions:\n${summary.definitions.map((d) => '• ${d.term}: ${d.definition}').join('\n')}'
                    : '';
                final fullText =
                    '${summary.documentTitle} - ${summary.summaryType.label}\n\n'
                    '${summary.content}\n\nKey Takeaways:\n'
                    '${summary.keyPoints.map((p) => '• $p').join('\n')}'
                    '$defsPart';
                Clipboard.setData(ClipboardData(text: fullText));
                context.showSnackBar('Summary copied to clipboard.');
              },
            ),
            IconButton(
              icon: const Icon(Icons.download_rounded),
              tooltip: 'Download Markdown',
              onPressed: () {
                final defsMd = summary.definitions.isNotEmpty
                    ? '\n\n## Key Definitions\n${summary.definitions.map((d) => '- **${d.term}**: ${d.definition}').join('\n')}'
                    : '';
                final mdText =
                    '# ${summary.documentTitle}\n\n'
                    '**Length:** ${summary.summaryLength.tag} | **Type:** ${summary.summaryType.label}\n\n'
                    '## Overview\n${summary.content}\n\n'
                    '## Core Takeaways\n${summary.keyPoints.map((p) => '- $p').join('\n')}'
                    '$defsMd';
                Clipboard.setData(ClipboardData(text: mdText));
                context.showSnackBar(
                  'Summary Markdown formatted & copied to clipboard.',
                );
              },
            ),
          ],
        ],
      ),
      body: genState.isLoading
          ? const Center(
              child: AppLoading(
                message: 'SummarizeAI is synthesizing your summary...',
              ),
            )
          : genState.error != null
          ? AppErrorView(
              message: genState.error!,
              onRetry: () {
                ref
                    .read(summaryGenerationNotifierProvider.notifier)
                    .generate(
                      documentId: source?.id ?? documentId,
                      documentTitle: source?.title ?? 'Study Notes',
                      type: selectedType,
                      length: selectedLength,
                      sourceType: source?.type ?? SummarySourceType.document,
                      rawText: source?.rawText,
                    );
              },
            )
          : summary == null
          ? AppEmptyState(
              icon: Icons.article_outlined,
              title: 'No Summary Generated',
              message:
                  'Configure your summary options to generate AI insights.',
              actionLabel: 'Configure Summary',
              onAction: () => Navigator.of(context).pop(),
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 850),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Refined Document Header & Metadata Strip
                      _buildDocumentHeaderCard(summary, source),

                      const SizedBox(height: AppSpacing.lg),

                      // 2. Structured Overview Card
                      _buildOverviewCard(summary),

                      const SizedBox(height: AppSpacing.xl),

                      // 3. Core Takeaways & Findings Card
                      if (summary.keyPoints.isNotEmpty) ...[
                        _buildKeyPointsSection(context, summary),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 4. Focus Card: Key Definitions (ONLY if selected AND non-empty)
                      if (summary.focusAreas.contains('key_definitions') &&
                          summary.definitions.isNotEmpty) ...[
                        _buildDefinitionsSection(summary),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 5. Focus Card: Formulas & Math (ONLY if selected AND non-empty)
                      if (summary.focusAreas.contains('formulas_math') &&
                          summary.formulas.isNotEmpty) ...[
                        _buildFormulasSection(summary),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 6. Focus Card: Exam High-Yield Points (ONLY if selected AND non-empty)
                      if (summary.focusAreas.contains('exam_high_yield') &&
                          summary.examPoints.isNotEmpty) ...[
                        _buildExamPointsSection(summary),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 7. Focus Card: Simple Explanation (ONLY if selected AND non-empty)
                      if (summary.focusAreas.contains('simple_explanation') &&
                          summary.simpleExplanation != null &&
                          summary.simpleExplanation!.trim().isNotEmpty) ...[
                        _buildSimpleExplanationSection(summary),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 8. Focus Card: Step-by-Step Explanation (ONLY if selected AND non-empty)
                      if (summary.focusAreas.contains('step_by_step') &&
                          summary.stepByStep.isNotEmpty) ...[
                        _buildStepByStepSection(summary),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 9. Source References (when available)
                      if (summary.sourceReferences.isNotEmpty) ...[
                        _buildSourceReferencesSection(summary),
                        const SizedBox(height: AppSpacing.xl),
                      ],

                      // 6. Action Row (Regenerate & Save)
                      _buildActionButtonsRow(
                        context,
                        ref,
                        summary,
                        source,
                        selectedType,
                        selectedLength,
                        genState.isLoading,
                      ),

                      const SizedBox(height: AppSpacing.xxl),

                      // 7. Streamlined "Suggested Next Actions" (ONLY 2 CARDS)
                      _buildSuggestedNextActions(context, ref, summary),

                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  /// 1. Document Header & Metadata Strip
  Widget _buildDocumentHeaderCard(SummaryModel summary, SummarySource? source) {
    final title = summary.documentTitle.isNotEmpty
        ? summary.documentTitle
        : (source?.title ?? 'Study Material');

    final bool isPptx = title.toLowerCase().endsWith('.pptx') ||
        title.toLowerCase().endsWith('.ppt');
    final bool isPdf = title.toLowerCase().endsWith('.pdf');
    final bool isUrl = title.startsWith('http://') ||
        title.startsWith('https://') ||
        (source?.webUrl != null && source!.webUrl!.isNotEmpty);
    final bool isPasted = summary.sourceType == SummarySourceType.pastedText;

    final IconData sourceIcon = isPptx
        ? Icons.slideshow_rounded
        : (isPdf
            ? Icons.picture_as_pdf_rounded
            : (isUrl ? Icons.language_rounded : Icons.edit_note_rounded));

    final String sourceLabel = isPptx
        ? 'PPTX'
        : (isPdf
            ? 'PDF'
            : (isUrl ? 'URL' : (isPasted ? 'Text' : 'Doc')));

    final int words = summary.content.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final int readMinutes = (words / 180).ceil().clamp(1, 60);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  sourceIcon,
                  color: AppColors.primaryDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: AppColors.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${summary.summaryType.label} • ${summary.difficulty.label} Level',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: AppSpacing.roundedFull,
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 13,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'AI Synthesized',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm + 2),
          // Metadata Chips Strip
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildMetadataPill(
                icon: sourceIcon,
                label: sourceLabel,
                color: AppColors.primaryDark,
                bgColor: AppColors.primaryLight,
              ),
              _buildMetadataPill(
                icon: Icons.format_align_left_rounded,
                label: '${summary.summaryLength.tag} Length',
                color: AppColors.textPrimary,
                bgColor: AppColors.background,
              ),
              _buildMetadataPill(
                icon: Icons.timer_outlined,
                label: '~$readMinutes min read',
                color: AppColors.textSecondary,
                bgColor: AppColors.background,
              ),
              if (summary.keyPoints.isNotEmpty)
                _buildMetadataPill(
                  icon: Icons.checklist_rounded,
                  label: '${summary.keyPoints.length} Key Points',
                  color: AppColors.primaryDark,
                  bgColor: AppColors.primaryLight,
                ),
              if (summary.focusAreas.contains('key_definitions') &&
                  summary.definitions.isNotEmpty)
                _buildMetadataPill(
                  icon: Icons.menu_book_rounded,
                  label: '${summary.definitions.length} Definitions',
                  color: const Color(0xFF0284C7),
                  bgColor: const Color(0xFFE0F2FE),
                ),
              if (summary.focusAreas.contains('formulas_math') &&
                  summary.formulas.isNotEmpty)
                _buildMetadataPill(
                  icon: Icons.calculate_outlined,
                  label: '${summary.formulas.length} Formulas',
                  color: const Color(0xFF16A34A),
                  bgColor: const Color(0xFFDCFCE7),
                ),
              if (summary.focusAreas.contains('exam_high_yield') &&
                  summary.examPoints.isNotEmpty)
                _buildMetadataPill(
                  icon: Icons.crisis_alert_rounded,
                  label: '${summary.examPoints.length} High-Yield',
                  color: const Color(0xFFD97706),
                  bgColor: const Color(0xFFFEF3C7),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetadataPill({
    required IconData icon,
    required String label,
    required Color color,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// 2. Structured Overview Card
  Widget _buildOverviewCard(SummaryModel summary) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.format_quote_rounded,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Text(
                  summary.summaryType == SummaryType.shortSummary
                      ? 'Executive Synthesis'
                      : summary.summaryType.label,
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  summary.difficulty.label,
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          SelectableText(
            summary.content,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              fontSize: 15,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }

  /// 3. Core Takeaways & Findings Section
  Widget _buildKeyPointsSection(BuildContext context, SummaryModel summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Core Takeaways & Findings',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 14),
              label: const Text(
                'Copy Key Points',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryDark,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () {
                final text = summary.keyPoints
                    .asMap()
                    .entries
                    .map((e) => '${e.key + 1}. ${e.value}')
                    .join('\n');
                Clipboard.setData(ClipboardData(text: text));
                context.showSnackBar('Key takeaways copied to clipboard.');
              },
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...summary.keyPoints.asMap().entries.map((entry) {
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: AppSpacing.subtleShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 2),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${entry.key + 1}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: SelectableText(
                    entry.value,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// 4. Key Definitions & Vocabulary Section
  Widget _buildDefinitionsSection(SummaryModel summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Key Definitions & Vocabulary',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${summary.definitions.length}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...summary.definitions.map((def) {
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: AppSpacing.subtleShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                  ),
                  child: Text(
                    def.term,
                    style: AppTypography.labelMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  def.definition,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// Formulas & Math Section
  Widget _buildFormulasSection(SummaryModel summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.calculate_outlined,
              size: 19,
              color: Color(0xFF344C18),
            ),
            const SizedBox(width: 8),
            Text(
              'Formulas & Math',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${summary.formulas.length}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF16A34A),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...summary.formulas.map((item) {
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: AppSpacing.subtleShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F5EE),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFDCE3D3)),
                  ),
                  child: SelectableText(
                    item.formula,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF182012),
                      fontSize: 14,
                    ),
                  ),
                ),
                if (item.explanation.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SelectableText(
                    item.explanation,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }

  /// Exam High-Yield Points Section
  Widget _buildExamPointsSection(SummaryModel summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.crisis_alert_rounded,
              size: 19,
              color: Color(0xFF344C18),
            ),
            const SizedBox(width: 8),
            Text(
              'Exam High-Yield Points',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                '${summary.examPoints.length}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...summary.examPoints.map((point) {
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: AppSpacing.subtleShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.star_rounded,
                    size: 18,
                    color: Color(0xFFD97706),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SelectableText(
                    point,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// Simple Explanation Section
  Widget _buildSimpleExplanationSection(SummaryModel summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.lightbulb_outline_rounded,
              size: 19,
              color: Color(0xFF344C18),
            ),
            const SizedBox(width: 8),
            Text(
              'Simple Explanation (Plain English)',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: const Color(0xFFF9FAF7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFDCE3D3)),
            boxShadow: AppSpacing.subtleShadow,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEBF1E3),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.auto_stories_rounded,
                  size: 18,
                  color: Color(0xFF344C18),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SelectableText(
                  summary.simpleExplanation!,
                  style: AppTypography.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Step-by-Step Explanation Section
  Widget _buildStepByStepSection(SummaryModel summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.format_list_numbered_rounded,
              size: 19,
              color: Color(0xFF344C18),
            ),
            const SizedBox(width: 8),
            Text(
              'Step-by-Step Explanation',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${summary.stepByStep.length} Steps',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...summary.stepByStep.asMap().entries.map((entry) {
          final index = entry.key + 1;
          final step = entry.value;
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: AppSpacing.subtleShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF344C18),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SelectableText(
                    step,
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  /// 5. Source References
  Widget _buildSourceReferencesSection(SummaryModel summary) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Document Source References',
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: summary.sourceReferences.map((r) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    const Icon(
                      Icons.link_rounded,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r,
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  /// 6. Action Buttons Row (Regenerate & Save)
  Widget _buildActionButtonsRow(
    BuildContext context,
    WidgetRef ref,
    SummaryModel summary,
    SummarySource? source,
    SummaryType selectedType,
    SummaryLength selectedLength,
    bool isLoading,
  ) {
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: 'Regenerate',
            variant: AppButtonVariant.outline,
            icon: Icons.refresh_rounded,
            isLoading: isLoading,
            onPressed: isLoading
                ? null
                : () {
                    ref
                        .read(summaryGenerationNotifierProvider.notifier)
                        .generate(
                          documentId: source?.id ?? documentId,
                          documentTitle:
                              source?.title ?? summary.documentTitle,
                          type: selectedType,
                          length: selectedLength,
                          sourceType: source?.type ?? summary.sourceType,
                          rawText: source?.rawText,
                          fileBytes: source?.fileBytes,
                          fileName: source?.fileName,
                          webUrl: source?.webUrl,
                        );
                  },
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: AppButton(
            label: summary.isSaved ? 'Saved' : 'Save Summary',
            icon: summary.isSaved
                ? Icons.bookmark_rounded
                : Icons.bookmark_add_rounded,
            backgroundColor:
                summary.isSaved ? AppColors.primaryDark : AppColors.primary,
            textColor: Colors.white,
            onPressed: () {
              ref
                  .read(summaryGenerationNotifierProvider.notifier)
                  .toggleSave();
              context.showSnackBar(
                summary.isSaved
                    ? 'Removed from saved collection.'
                    : 'Saved to library collection.',
              );
            },
          ),
        ),
      ],
    );
  }

  /// 7. Streamlined "Suggested Next Actions" (ONLY 2 FUNCTIONAL CARDS)
  Widget _buildSuggestedNextActions(
    BuildContext context,
    WidgetRef ref,
    SummaryModel summary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Suggested Next Actions',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: AppSpacing.roundedFull,
              ),
              child: const Text(
                'STUDY WORKFLOWS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        // Card 1 — Schedule Notifications (Routes directly to Step 1 Plan Configuration with material pre-loaded)
        SummaryActionCard(
          title: 'Schedule Notifications',
          subtitle: 'Set smart study reminders directly from this document',
          icon: Icons.notifications_active_rounded,
          iconColor: const Color(0xFFD97706),
          bgColor: const Color(0xFFFEF3C7),
          badge: 'Study Planner',
          onTap: () {
            context.pushNamed(
              RouteNames.studyPlanSetup,
              queryParameters: {
                if (summary.documentId.isNotEmpty) 'id': summary.documentId,
                'step': '1',
              },
              extra: {
                'id': summary.documentId,
                'step': 1,
                'title': summary.documentTitle,
                'overview': summary.content,
                'keyPoints': summary.keyPoints,
                'sourceType': summary.sourceType.name,
              },
            );
          },
        ),

        const SizedBox(height: AppSpacing.sm),

        // Card 2 — Convert to Tasks (Routes directly to Task Creation / Action Items with key points pre-populated)
        SummaryActionCard(
          title: 'Convert to Tasks',
          subtitle: 'Turn key points into actionable daily study tasks',
          icon: Icons.task_alt_rounded,
          iconColor: const Color(0xFF2563EB),
          bgColor: const Color(0xFFEFF6FF),
          badge: 'Task Manager',
          onTap: () {
            context.pushNamed(
              RouteNames.actionItems,
              pathParameters: {
                'id': summary.documentId.isNotEmpty
                    ? summary.documentId
                    : 'doc-summary',
              },
              extra: {
                'title': summary.documentTitle,
                'keyPoints': summary.keyPoints,
                'content': summary.content,
              },
            );
          },
        ),
      ],
    );
  }
}
