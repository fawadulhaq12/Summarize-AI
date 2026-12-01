import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../../domain/utils/summary_export_formatter.dart';
import '../providers/summary_provider.dart';
import '../widgets/summary_action_card.dart';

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
      context.showSnackBar('Summary copied to clipboard.');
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
        context.showSnackBar(
          'Exported ${result.fileName ?? fileName}',
        );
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

  Future<void> _handleCopyKeyPoints(SummaryModel summary) async {
    final text = summary.keyPoints
        .asMap()
        .entries
        .map((e) => '${e.key + 1}. ${e.value.trim()}')
        .join('\n');
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      context.showSnackBar('Key takeaways copied to clipboard.');
    } catch (_) {
      if (!mounted) return;
      context.showSnackBar(
        'Unable to copy key takeaways.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final docAsync = ref.watch(documentDetailsProvider(widget.documentId));
    final genState = ref.watch(summaryGenerationNotifierProvider);
    final palette = _SummaryPalette.of(context);

    // Resolve source
    SummarySource? source = widget.initialSource;
    source ??= ref.watch(currentSummarySourceProvider);
    if (source != null && source.id != widget.documentId) {
      source = null;
    }
    source ??= ref.watch(summarySourceRegistryProvider)[widget.documentId];

    final isPasted = widget.documentId.startsWith('text-');
    if (source == null && isPasted) {
      source = SummarySource.fromPastedText(
        id: widget.documentId,
        text: 'Pasted study notes',
      );
    } else if (source == null && docAsync.value != null) {
      source = SummarySource.fromDocument(docAsync.value!);
    }

    // Use live state summary when it matches this route's documentId/summaryId;
    // otherwise load persisted summary from documentSummaryProvider when reopened.
    final SummaryModel? matchingStateSummary = genState.summary != null &&
            (genState.summary!.documentId == widget.documentId ||
                genState.summary!.id == widget.documentId ||
                widget.documentId.isEmpty)
        ? genState.summary
        : null;

    final AsyncValue<SummaryModel?>? persistedAsync =
        matchingStateSummary == null && !genState.isLoading && genState.error == null
            ? ref.watch(documentSummaryProvider(widget.documentId))
            : null;

    final SummaryModel? summary =
        matchingStateSummary ?? persistedAsync?.valueOrNull;

    final bool isLoadingBody =
        genState.isLoading || (persistedAsync?.isLoading ?? false);

    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 600 ? AppSpacing.md : AppSpacing.lg;
    final useCompactStartTitle = summary != null && screenWidth < 520;

    return AppScaffold(
      backgroundColor: palette.background,
      appBar: AppTransparentAppBar(
        title: 'Generated Summary',
        centerTitle: !useCompactStartTitle,
        leadingWidth: useCompactStartTitle ? 48 : null,
        titleSpacing: useCompactStartTitle ? 0 : null,
        iconColor: palette.textPrimary,
        titleColor: palette.textPrimary,
        titleWidget: useCompactStartTitle
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  'Generated Summary',
                  maxLines: 1,
                  style: AppTypography.titleLarge.copyWith(
                    fontSize: screenWidth < 360 ? 16.5 : 17.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
              )
            : null,
        fallbackRouteName: RouteNames.documents,
        actions: summary == null
            ? null
            : [
                _HeaderActionButton(
                  tooltip:
                      summary.isSaved ? 'Remove from Saved' : 'Save Summary',
                  semanticLabel:
                      summary.isSaved ? 'Remove from Saved' : 'Save Summary',
                  isLoading: genState.isSaving,
                  icon: summary.isSaved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color:
                      summary.isSaved ? palette.primary : palette.textPrimary,
                  onPressed: genState.isSaving
                      ? null
                      : () => _handleToggleSave(summary),
                ),
                _HeaderActionButton(
                  tooltip: 'Copy Summary',
                  semanticLabel: 'Copy complete summary',
                  icon: Icons.copy_rounded,
                  color: palette.textPrimary,
                  onPressed: () => _handleCopySummary(summary, source),
                ),
                _HeaderActionButton(
                  tooltip: 'Download Markdown',
                  semanticLabel: 'Download summary as Markdown file',
                  isLoading: _isExporting,
                  icon: Icons.download_rounded,
                  color: palette.textPrimary,
                  onPressed: _isExporting
                      ? null
                      : () => _handleDownloadMarkdown(summary, source),
                ),
                const SizedBox(width: 4),
              ],
      ),
      body: isLoadingBody
          ? const Center(
              child: AppLoading(
                message: 'SummarizeAI is synthesizing your summary...',
              ),
            )
          : genState.error != null
              ? AppErrorView(
                  message: genState.error!,
                  onRetry: () {
                    final activeLength =
                        ref.read(selectedSummaryLengthProvider);
                    final activeDifficulty =
                        ref.read(selectedStudyDifficultyProvider);
                    final extractConcepts =
                        ref.read(extractKeyConceptsProvider);
                    final extractFormulas = ref.read(extractFormulasProvider);
                    final extractExamPoints =
                        ref.read(extractExamPointsProvider);
                    final extractSimpleExplanation =
                        ref.read(extractSimpleExplanationProvider);
                    final extractStepByStepExplanation =
                        ref.read(extractStepByStepExplanationProvider);

                    final List<String> activeFocus = [];
                    if (extractConcepts) activeFocus.add('key_definitions');
                    if (extractFormulas) activeFocus.add('formulas_math');
                    if (extractExamPoints) activeFocus.add('exam_high_yield');
                    if (extractSimpleExplanation) {
                      activeFocus.add('simple_explanation');
                    }
                    if (extractStepByStepExplanation) {
                      activeFocus.add('step_by_step');
                    }

                    final SummaryType activeType =
                        activeLength == SummaryLength.short
                            ? SummaryType.shortSummary
                            : activeLength == SummaryLength.long
                                ? SummaryType.detailedSummary
                                : SummaryType.studyNotes;

                    ref
                        .read(summaryGenerationNotifierProvider.notifier)
                        .generate(
                          documentId: source?.id ?? widget.documentId,
                          documentTitle: source?.title ?? 'Study Notes',
                          type: activeType,
                          length: activeLength,
                          difficulty: activeDifficulty,
                          sourceType:
                              source?.type ?? SummarySourceType.document,
                          rawText: source?.rawText,
                          fileBytes: source?.fileBytes,
                          fileName: source?.fileName,
                          webUrl: source?.webUrl,
                          focusOptions: activeFocus,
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
                        padding: EdgeInsets.symmetric(
                          horizontal: horizontalPadding,
                          vertical: AppSpacing.md,
                        ),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 850),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // 1. Clean Document Information Header
                              _buildDocumentHeaderCard(
                                summary,
                                source,
                                palette,
                              ),

                              const SizedBox(height: AppSpacing.lg),

                              // 2. Neutral Executive Overview Card
                              _buildOverviewCard(summary, palette),

                              // 3. Core Takeaways & Findings
                              if (summary.keyPoints.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.lg),
                                _buildKeyPointsSection(
                                  summary,
                                  palette,
                                ),
                              ],

                              // 4. Focus Section: Key Definitions (ONLY if selected)
                              if (summary.focusAreas
                                  .contains('key_definitions')) ...[
                                const SizedBox(height: AppSpacing.lg),
                                if (summary.definitions.isNotEmpty)
                                  _buildDefinitionsSection(summary, palette)
                                else
                                  _buildNonApplicableFocusCard(
                                    icon: Icons.menu_book_rounded,
                                    title: 'Key Definitions',
                                    message:
                                        'No distinct specialized definitions found in the provided source material.',
                                    palette: palette,
                                  ),
                              ],

                              // 5. Focus Section: Formulas & Math (ONLY if selected)
                              if (summary.focusAreas
                                  .contains('formulas_math')) ...[
                                const SizedBox(height: AppSpacing.lg),
                                if (summary.formulas.isNotEmpty)
                                  _buildFormulasSection(summary, palette)
                                else
                                  _buildNonApplicableFocusCard(
                                    icon: Icons.calculate_outlined,
                                    title: 'Formulas & Math',
                                    message:
                                        'No mathematical formulas or quantitative relationships found in the provided source material.',
                                    palette: palette,
                                  ),
                              ],

                              // 6. Focus Section: Exam High-Yield Points (ONLY if selected AND non-empty)
                              if (summary.focusAreas
                                      .contains('exam_high_yield') &&
                                  summary.examPoints.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.lg),
                                _buildExamPointsSection(summary, palette),
                              ],

                              // 7. Focus Section: Simple Explanation (ONLY if selected AND non-empty)
                              if (summary.focusAreas
                                      .contains('simple_explanation') &&
                                  summary.simpleExplanation != null &&
                                  summary.simpleExplanation!
                                      .trim()
                                      .isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.lg),
                                _buildSimpleExplanationSection(
                                  summary,
                                  palette,
                                ),
                              ],

                              // 8. Focus Section: Step-by-Step Explanation (ONLY if selected AND non-empty)
                              if (summary.focusAreas.contains('step_by_step') &&
                                  summary.stepByStep.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.lg),
                                _buildStepByStepSection(summary, palette),
                              ],

                              // 9. Source References (when available)
                              if (summary.sourceReferences.isNotEmpty) ...[
                                const SizedBox(height: AppSpacing.lg),
                                _buildSourceReferencesSection(summary, palette),
                              ],

                              const SizedBox(height: AppSpacing.xl),

                              // 10. Action Row (Regenerate & Save)
                              _buildActionButtonsRow(
                                summary: summary,
                                source: source,
                                isLoading: genState.isLoading,
                                isSaving: genState.isSaving,
                                palette: palette,
                              ),

                              const SizedBox(height: AppSpacing.xl),

                              // 11. Suggested Next Actions (ONLY 2 Workflows)
                              _buildSuggestedNextActions(
                                summary,
                                palette,
                              ),

                              const SizedBox(height: AppSpacing.xl),
                            ],
                          ),
                        ),
                      ),
                    ),
    );
  }

  /// 1. Clean Document Information Header
  Widget _buildDocumentHeaderCard(
    SummaryModel summary,
    SummarySource? source,
    _SummaryPalette palette,
  ) {
    final title = summary.documentTitle.trim().isNotEmpty
        ? summary.documentTitle.trim()
        : (source?.title ?? 'Study Material');

    final sourceLabel = SummaryExportFormatter.sourceDisplayLabel(
      summary,
      source: source,
    );
    final bool isPptx = sourceLabel == 'PPTX';
    final bool isPdf = sourceLabel == 'PDF';
    final bool isUrl = sourceLabel == 'Web Link';

    final IconData sourceIcon = isPptx
        ? Icons.slideshow_rounded
        : (isPdf
            ? Icons.picture_as_pdf_rounded
            : (isUrl ? Icons.language_rounded : Icons.description_outlined));

    final int readMinutes = SummaryExportFormatter.estimateReadingMinutes(
      summary,
    );

    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: palette.border),
        boxShadow: palette.shadows,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: palette.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              sourceIcon,
              color: palette.primaryDark,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 13,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'AI-generated study notes',
                        textAlign: TextAlign.start,
                        style: AppTypography.labelSmall.copyWith(
                          color: palette.primaryDark,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  title,
                  textAlign: TextAlign.start,
                  style: AppTypography.titleLarge.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 17.5,
                    height: 1.32,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                _MetadataInlineText(
                  parts: [
                    sourceLabel,
                    summary.summaryLength.label,
                    '$readMinutes min read',
                    summary.difficulty.label,
                  ],
                  color: palette.textSecondary,
                  separatorColor: palette.textTertiary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 2. Neutral Executive Overview Card
  Widget _buildOverviewCard(SummaryModel summary, _SummaryPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.subject_rounded,
          title: 'Executive Overview',
          palette: palette,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
            boxShadow: palette.shadows,
          ),
          child: SelectableText(
            summary.content.trim(),
            textAlign: TextAlign.start,
            style: AppTypography.bodyLarge.copyWith(
              color: palette.textPrimary,
              fontSize: 15,
              height: 1.58,
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
            ),
          ),
        ),
      ],
    );
  }

  /// 3. Core Takeaways & Findings Section (Single Grouped Card)
  Widget _buildKeyPointsSection(SummaryModel summary, _SummaryPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.checklist_rounded,
          title: 'Core Takeaways & Findings',
          countText: '${summary.keyPoints.length}',
          palette: palette,
          trailing: TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 14),
            label: const Text(
              'Copy Key Points',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            style: TextButton.styleFrom(
              foregroundColor: palette.primaryDark,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              minimumSize: const Size(0, 36),
            ),
            onPressed: () => _handleCopyKeyPoints(summary),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
            boxShadow: palette.shadows,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _interleaveDividers(
              summary.keyPoints.asMap().entries.map((entry) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: palette.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${entry.key + 1}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.primaryDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: SelectableText(
                        entry.value.trim(),
                        textAlign: TextAlign.start,
                        style: AppTypography.bodyLarge.copyWith(
                          color: palette.textPrimary,
                          fontSize: 14.5,
                          height: 1.55,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
              palette.border,
            ),
          ),
        ),
      ],
    );
  }

  /// 4. Key Definitions & Vocabulary Section (Single Grouped Card)
  Widget _buildDefinitionsSection(
    SummaryModel summary,
    _SummaryPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.menu_book_rounded,
          title: 'Key Definitions & Vocabulary',
          countText: '${summary.definitions.length}',
          palette: palette,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
            boxShadow: palette.shadows,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _interleaveDividers(
              summary.definitions.map((def) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      def.term.trim(),
                      textAlign: TextAlign.start,
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.primaryDark,
                        fontSize: 15,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      def.definition.trim(),
                      textAlign: TextAlign.start,
                      style: AppTypography.bodyLarge.copyWith(
                        color: palette.textPrimary,
                        fontSize: 14.5,
                        height: 1.55,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                );
              }).toList(),
              palette.border,
            ),
          ),
        ),
      ],
    );
  }

  /// 5. Formulas & Math Section (Single Grouped Card)
  Widget _buildFormulasSection(SummaryModel summary, _SummaryPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.calculate_outlined,
          title: 'Formulas & Math',
          countText: '${summary.formulas.length}',
          palette: palette,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
            boxShadow: palette.shadows,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _interleaveDividers(
              summary.formulas.map((item) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceSubtle,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.border),
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SelectableText(
                          item.formula.trim(),
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ),
                    if (item.explanation.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SelectableText(
                        item.explanation.trim(),
                        textAlign: TextAlign.start,
                        style: AppTypography.bodyLarge.copyWith(
                          color: palette.textSecondary,
                          fontSize: 14.5,
                          height: 1.5,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ],
                );
              }).toList(),
              palette.border,
            ),
          ),
        ),
      ],
    );
  }

  /// 6. Exam High-Yield Points Section (Consistent Sage Palette)
  Widget _buildExamPointsSection(
    SummaryModel summary,
    _SummaryPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.crisis_alert_rounded,
          title: 'Exam High-Yield Points',
          countText: '${summary.examPoints.length}',
          palette: palette,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
            boxShadow: palette.shadows,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _interleaveDividers(
              summary.examPoints.map((point) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Icon(
                        Icons.check_circle_outline_rounded,
                        size: 18,
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: SelectableText(
                        point.trim(),
                        textAlign: TextAlign.start,
                        style: AppTypography.bodyLarge.copyWith(
                          color: palette.textPrimary,
                          fontSize: 14.5,
                          height: 1.55,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
              palette.border,
            ),
          ),
        ),
      ],
    );
  }

  /// 7. Simple Explanation Section (Consistent with Overview)
  Widget _buildSimpleExplanationSection(
    SummaryModel summary,
    _SummaryPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.lightbulb_outline_rounded,
          title: 'Simple Explanation (Plain English)',
          palette: palette,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
            boxShadow: palette.shadows,
          ),
          child: SelectableText(
            summary.simpleExplanation!.trim(),
            textAlign: TextAlign.start,
            style: AppTypography.bodyLarge.copyWith(
              color: palette.textPrimary,
              fontSize: 15,
              height: 1.58,
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
            ),
          ),
        ),
      ],
    );
  }

  /// 8. Step-by-Step Explanation Section (Single Grouped Card)
  Widget _buildStepByStepSection(
    SummaryModel summary,
    _SummaryPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.format_list_numbered_rounded,
          title: 'Step-by-Step Explanation',
          countText: '${summary.stepByStep.length} steps',
          palette: palette,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
            boxShadow: palette.shadows,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _interleaveDividers(
              summary.stepByStep.asMap().entries.map((entry) {
                final index = entry.key + 1;
                final step = entry.value.trim();
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: palette.primarySoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$index',
                        style: TextStyle(
                          color: palette.primaryDark,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: SelectableText(
                        step,
                        textAlign: TextAlign.start,
                        style: AppTypography.bodyLarge.copyWith(
                          color: palette.textPrimary,
                          fontSize: 14.5,
                          height: 1.55,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
              palette.border,
            ),
          ),
        ),
      ],
    );
  }

  /// 9. Source References
  Widget _buildSourceReferencesSection(
    SummaryModel summary,
    _SummaryPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          icon: Icons.link_rounded,
          title: 'Document Source References',
          countText: '${summary.sourceReferences.length}',
          palette: palette,
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: AppSpacing.paddingMd,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _interleaveDividers(
              summary.sourceReferences.map((r) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        Icons.link_rounded,
                        size: 16,
                        color: palette.textTertiary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs + 2),
                    Expanded(
                      child: SelectableText(
                        r.trim(),
                        textAlign: TextAlign.start,
                        style: AppTypography.bodyMedium.copyWith(
                          color: palette.textSecondary,
                          fontSize: 13.5,
                          height: 1.45,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                );
              }).toList(),
              palette.border,
              spacing: 10,
            ),
          ),
        ),
      ],
    );
  }

  /// Contextual Note Card for Selected Focus with No Applicable Source Content
  Widget _buildNonApplicableFocusCard({
    required IconData icon,
    required String title,
    required String message,
    required _SummaryPalette palette,
  }) {
    return Container(
      padding: AppSpacing.paddingMd,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: palette.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: palette.textSecondary),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.start,
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  textAlign: TextAlign.start,
                  style: AppTypography.bodyMedium.copyWith(
                    color: palette.textSecondary,
                    fontSize: 13.5,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 10. Action Buttons Row (Regenerate & Save)
  Widget _buildActionButtonsRow({
    required SummaryModel summary,
    required SummarySource? source,
    required bool isLoading,
    required bool isSaving,
    required _SummaryPalette palette,
  }) {
    final regenerateButton = SizedBox(
      height: 50,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: isLoading
            ? null
            : () {
                final raw = source?.rawText ??
                    (summary.content.isNotEmpty ? summary.content : null);
                ref.read(summaryGenerationNotifierProvider.notifier).generate(
                      documentId: source?.id ?? widget.documentId,
                      documentTitle: source?.title ?? summary.documentTitle,
                      type: summary.summaryType,
                      length: summary.summaryLength,
                      difficulty: summary.difficulty,
                      sourceType: source?.type ?? summary.sourceType,
                      rawText: raw,
                      fileBytes: source?.fileBytes,
                      fileName: source?.fileName,
                      webUrl: source?.webUrl,
                      focusOptions: summary.focusAreas,
                    );
              },
        style: OutlinedButton.styleFrom(
          backgroundColor: palette.surface,
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.border, width: 1.4),
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: AppSpacing.roundedMd),
        ),
        child: isLoading
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: palette.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Regenerate',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleSmall.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    size: 19,
                    color: palette.textPrimary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Regenerate',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.titleSmall.copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );

    final Color saveBg =
        summary.isSaved ? palette.primaryDark : palette.primary;
    final Color saveFg = palette.isDark ? AppColors.darkBackground : Colors.white;

    final saveButton = SizedBox(
      height: 50,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppSpacing.roundedMd,
          boxShadow: palette.isDark ? null : AppSpacing.buttonShadow,
        ),
        child: ElevatedButton(
          onPressed: isSaving ? null : () => _handleToggleSave(summary),
          style: ElevatedButton.styleFrom(
            backgroundColor: saveBg,
            foregroundColor: saveFg,
            disabledBackgroundColor: saveBg.withValues(alpha: 0.7),
            disabledForegroundColor: saveFg.withValues(alpha: 0.8),
            elevation: 0,
            minimumSize: const Size(0, 50),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: AppSpacing.roundedMd),
          ),
          child: isSaving
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: saveFg,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        summary.isSaved ? 'Updating...' : 'Saving...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleSmall.copyWith(
                          color: saveFg,
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      summary.isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_add_rounded,
                      size: 19,
                      color: saveFg,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        summary.isSaved ? 'Saved' : 'Save Summary',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleSmall.copyWith(
                          color: saveFg,
                          fontWeight: FontWeight.w600,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14.5) / 14.5;
        final stackVertically = constraints.maxWidth < 330 || scale > 1.35;
        if (stackVertically) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              regenerateButton,
              const SizedBox(height: AppSpacing.sm),
              saveButton,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: regenerateButton),
            const SizedBox(width: AppSpacing.sm + 4),
            Expanded(child: saveButton),
          ],
        );
      },
    );
  }

  /// 11. Streamlined "Suggested Next Actions" (ONLY 2 FUNCTIONAL CARDS)
  Widget _buildSuggestedNextActions(
    SummaryModel summary,
    _SummaryPalette palette,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Suggested Next Actions',
          textAlign: TextAlign.start,
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: palette.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Card 1 — Schedule Notifications (Routes directly to Step 1 Plan Configuration with material pre-loaded)
        SummaryActionCard(
          title: 'Schedule Notifications',
          subtitle: 'Set smart study reminders directly from this document',
          icon: Icons.notifications_active_rounded,
          iconColor: palette.primaryDark,
          bgColor: palette.primarySoft,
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
          iconColor: palette.primaryDark,
          bgColor: palette.primarySoft,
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

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    String? countText,
    required _SummaryPalette palette,
    Widget? trailing,
  }) {
    final titleBlock = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: palette.primary),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 2,
            children: [
              Text(
                title,
                textAlign: TextAlign.start,
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: palette.textPrimary,
                ),
              ),
              if (countText != null && countText.isNotEmpty)
                Text(
                  '· $countText',
                  style: AppTypography.bodySmall.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    if (trailing == null) {
      return titleBlock;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth),
              child: titleBlock,
            ),
            trailing,
          ],
        );
      },
    );
  }

  List<Widget> _interleaveDividers(
    List<Widget> items,
    Color dividerColor, {
    double spacing = 12,
  }) {
    if (items.isEmpty) return const [];
    final result = <Widget>[];
    for (int i = 0; i < items.length; i++) {
      result.add(items[i]);
      if (i < items.length - 1) {
        result.add(SizedBox(height: spacing));
        result.add(
          Divider(
            height: 1,
            thickness: 1,
            color: dividerColor.withValues(alpha: 0.55),
          ),
        );
        result.add(SizedBox(height: spacing));
      }
    }
    return result;
  }
}

class _HeaderActionButton extends StatelessWidget {
  final String tooltip;
  final String semanticLabel;
  final IconData icon;
  final Color color;
  final bool isLoading;
  final VoidCallback? onPressed;

  const _HeaderActionButton({
    required this.tooltip,
    required this.semanticLabel,
    required this.icon,
    required this.color,
    this.isLoading = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      button: true,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: isLoading
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: color,
                ),
              )
            : Icon(icon, size: 21, color: color),
      ),
    );
  }
}

class _MetadataInlineText extends StatelessWidget {
  final List<String> parts;
  final Color color;
  final Color separatorColor;

  const _MetadataInlineText({
    required this.parts,
    required this.color,
    required this.separatorColor,
  });

  @override
  Widget build(BuildContext context) {
    final textStyle = AppTypography.bodySmall.copyWith(
      color: color,
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      height: 1.4,
    );

    final children = <Widget>[];
    for (int i = 0; i < parts.length; i++) {
      children.add(Text(parts[i], style: textStyle));
      if (i < parts.length - 1) {
        children.add(
          Text(
            '·',
            style: textStyle.copyWith(
              color: separatorColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      }
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
  }
}

class _SummaryPalette {
  final bool isDark;
  final Color background;
  final Color surface;
  final Color surfaceSubtle;
  final Color border;
  final Color primary;
  final Color primaryDark;
  final Color primarySoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final List<BoxShadow>? shadows;

  const _SummaryPalette({
    required this.isDark,
    required this.background,
    required this.surface,
    required this.surfaceSubtle,
    required this.border,
    required this.primary,
    required this.primaryDark,
    required this.primarySoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.shadows,
  });

  factory _SummaryPalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _SummaryPalette(
      isDark: isDark,
      background: isDark ? AppColors.darkBackground : AppColors.background,
      surface: isDark ? AppColors.darkSurface : AppColors.surface,
      surfaceSubtle:
          isDark ? AppColors.darkSurfaceSubtle : AppColors.surfaceSubtle,
      border: isDark ? AppColors.darkBorder : AppColors.border,
      primary: isDark ? AppColors.darkPrimary : AppColors.primary,
      primaryDark: isDark ? AppColors.darkPrimaryDark : AppColors.primaryDark,
      primarySoft:
          isDark ? AppColors.darkPrimaryContainer : AppColors.primaryLight,
      textPrimary: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
      textSecondary:
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
      textTertiary:
          isDark ? AppColors.darkTextTertiary : AppColors.textTertiary,
      shadows: isDark ? null : AppSpacing.subtleShadow,
    );
  }
}
