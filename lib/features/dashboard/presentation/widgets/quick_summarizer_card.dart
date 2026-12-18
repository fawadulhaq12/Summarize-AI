import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../summarizer/domain/models/summary_model.dart';
import '../../../summarizer/domain/models/summary_source.dart';
import '../../../summarizer/presentation/providers/summary_provider.dart';

class QuickSummarizerCard extends ConsumerStatefulWidget {
  final ValueChanged<String>? onSummarize;
  final VoidCallback? onUploadDocument;

  const QuickSummarizerCard({
    super.key,
    this.onSummarize,
    this.onUploadDocument,
  });

  @override
  ConsumerState<QuickSummarizerCard> createState() =>
      _QuickSummarizerCardState();
}

class _QuickSummarizerCardState extends ConsumerState<QuickSummarizerCard> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String? _validationError;
  bool _isProcessing = false;

  static const int _maxChars = 8000;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (_validationError != null && _textController.text.trim().isNotEmpty) {
      setState(() => _validationError = null);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _clearInput() {
    _textController.clear();
    setState(() => _validationError = null);
  }

  void _handleSummarize() {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _validationError = 'Please enter some text to summarize';
      });
      _focusNode.requestFocus();
      return;
    }

    if (text.length < 20) {
      setState(() {
        _validationError =
            'Please provide at least 20 characters for meaningful AI synthesis.';
      });
      return;
    }

    if (widget.onSummarize != null) {
      widget.onSummarize!(text);
      return;
    }

    setState(() {
      _validationError = null;
      _isProcessing = true;
    });

    final sourceId = 'text-${DateTime.now().millisecondsSinceEpoch}';
    final source = SummarySource.fromPastedText(id: sourceId, text: text);

    // Save in Riverpod state & registry
    ref.read(summarySourceRegistryProvider.notifier).register(source);
    ref.read(currentSummarySourceProvider.notifier).state = source;

    setState(() => _isProcessing = false);

    // Navigate to unified Text Summarizer
    context.pushNamed(RouteNames.summarize, extra: source);
  }

  void _handleUploadDocument() {
    if (widget.onUploadDocument != null) {
      widget.onUploadDocument!();
      return;
    }
    context.pushNamed(RouteNames.uploadDocument);
  }

  @override
  Widget build(BuildContext context) {
    final text = _textController.text;
    final charCount = text.length;
    final isNotEmpty = text.trim().isNotEmpty;
    final words = text.trim().isEmpty
        ? 0
        : text.trim().split(RegExp(r'\s+')).length;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedLg,
        border: Border.all(
          color: _validationError != null
              ? AppColors.of(context).error
              : (_focusNode.hasFocus
                    ? AppColors.primary
                    : AppColors.of(context).border),
          width: _focusNode.hasFocus ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, Color(0xFF6366F1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: AppSpacing.roundedMd,
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Quick Summarizer',
                            style: AppTypography.of(context).titleMedium!
                                .copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.of(context).textPrimary,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.of(context).primaryLight,
                            borderRadius: AppSpacing.roundedFull,
                          ),
                          child: Text(
                            'Instant',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.of(context).primaryAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Paste notes, an article, or meeting notes to get an instant summary',
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (isNotEmpty)
                IconButton(
                  onPressed: _clearInput,
                  icon: Icon(
                    Icons.clear_rounded,
                    color: AppColors.of(context).textTertiary,
                    size: 20,
                  ),
                  tooltip: 'Clear text',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // Text Input Field
          TextField(
            controller: _textController,
            focusNode: _focusNode,
            maxLines: 4,
            minLines: 3,
            maxLength: _maxChars,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            style: AppTypography.of(context).bodyMedium!.copyWith(
              color: AppColors.of(context).textPrimary,
              height: 1.4,
            ),
            decoration: InputDecoration(
              hintText:
                  'Paste raw text, lecture notes, or meeting transcripts here...\n\nExample: "The transformer architecture relies entirely on self-attention mechanisms..."',
              hintStyle: AppTypography.of(context).bodyMedium!.copyWith(
                color: AppColors.of(context).textTertiary,
                fontSize: 13,
              ),
              filled: true,
              fillColor: AppColors.of(
                context,
              ).background.withValues(alpha: 0.6),
              border: OutlineInputBorder(
                borderRadius: AppSpacing.roundedMd,
                borderSide: BorderSide(
                  color: AppColors.of(context).border.withValues(alpha: 0.7),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppSpacing.roundedMd,
                borderSide: BorderSide(
                  color: AppColors.of(context).border.withValues(alpha: 0.7),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppSpacing.roundedMd,
                borderSide: BorderSide(
                  color: AppColors.of(context).primaryAccent,
                  width: 1.5,
                ),
              ),
              counterText: '',
              contentPadding: const EdgeInsets.all(AppSpacing.md),
            ),
          ),

          // Validation Error if any
          if (_validationError != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppColors.of(context).error,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _validationError!,
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: AppSpacing.sm),

          // Pre-summarization configuration options (Length, Concepts & Flashcards)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.of(context).background.withValues(alpha: 0.5),
              borderRadius: AppSpacing.roundedSm,
              border: Border.all(
                color: AppColors.of(context).border.withValues(alpha: 0.5),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 14,
                      color: AppColors.of(context).textSecondary,
                    ),
                    Text(
                      'Length:',
                      style: AppTypography.of(context).labelSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.of(context).textSecondary,
                        fontSize: 11,
                      ),
                    ),
                    _buildQuickLengthChip(ref, SummaryLength.short, 'Short'),
                    _buildQuickLengthChip(ref, SummaryLength.medium, 'Medium'),
                    _buildQuickLengthChip(ref, SummaryLength.long, 'In-Depth'),
                  ],
                ),
                InkWell(
                  onTap: () {
                    final current = ref.read(
                      autoGenerateFlashcardsNotificationProvider,
                    );
                    ref
                            .read(
                              autoGenerateFlashcardsNotificationProvider
                                  .notifier,
                            )
                            .state =
                        !current;
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        ref.watch(autoGenerateFlashcardsNotificationProvider)
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 16,
                        color:
                            ref.watch(
                              autoGenerateFlashcardsNotificationProvider,
                            )
                            ? AppColors.of(context).primaryAccent
                            : AppColors.of(context).textTertiary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Notification Flashcards',
                          style: AppTypography.of(context).labelSmall!.copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color:
                                ref.watch(
                                  autoGenerateFlashcardsNotificationProvider,
                                )
                                ? AppColors.of(context).primaryAccent
                                : AppColors.of(context).textSecondary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Responsive Footer Bar
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 560;

              final counterWidget = Text(
                '$charCount chars • ~$words words',
                style: AppTypography.of(context).bodySmall!.copyWith(
                  color: charCount > _maxChars * 0.9
                      ? AppColors.of(context).warning
                      : AppColors.of(context).textSecondary,
                  fontSize: 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              );

              Widget uploadButton = OutlinedButton.icon(
                onPressed: _isProcessing ? null : _handleUploadDocument,
                icon: const Icon(Icons.upload_file_rounded, size: 18),
                label: const Text('Upload Document'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.of(context).primaryAccent,
                  side: BorderSide(color: AppColors.of(context).border),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  minimumSize: const Size(0, 42),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppSpacing.roundedMd,
                  ),
                ),
              );

              Widget summarizeButton = ElevatedButton.icon(
                onPressed: _isProcessing ? null : _handleSummarize,
                icon: _isProcessing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(_isProcessing ? 'Analyzing...' : 'Summarize'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  minimumSize: const Size(0, 42),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppSpacing.roundedMd,
                  ),
                ),
              );

              if (!isWide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: counterWidget),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Supports PDF, DOCX, TXT',
                            style: AppTypography.of(context).labelSmall!
                                .copyWith(
                                  color: AppColors.of(context).textTertiary,
                                  fontSize: 11,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(child: uploadButton),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(child: summarizeButton),
                      ],
                    ),
                  ],
                );
              }

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: counterWidget),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      uploadButton,
                      const SizedBox(width: AppSpacing.sm),
                      summarizeButton,
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickLengthChip(
    WidgetRef ref,
    SummaryLength length,
    String label,
  ) {
    final selected = ref.watch(selectedSummaryLengthProvider) == length;
    return InkWell(
      onTap: () {
        ref.read(selectedSummaryLengthProvider.notifier).state = length;
      },
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? Colors.white
                : AppColors.of(context).textSecondary,
          ),
        ),
      ),
    );
  }
}
