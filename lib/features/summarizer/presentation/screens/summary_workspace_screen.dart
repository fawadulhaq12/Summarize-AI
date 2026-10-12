import '../../../../core/services/document_picker_service.dart';
import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../dashboard/presentation/widgets/recent_summaries_section.dart';
import '../../../documents/domain/models/upload_file_info.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../providers/summary_provider.dart';

/// Focused, dedicated Summarization Workspace Screen in Summarize AI.
/// Provides a unified, modern workflow:
/// 1. Paste / Type Content (primary focal point)
/// 2. Upload Document (secondary input directly below)
/// 3. Summary Length Selection
/// 4. Focus & Concepts Extraction
/// 5. Generate Summary Action
/// 6. Recent Summaries list
class SummaryWorkspaceScreen extends ConsumerStatefulWidget {
  const SummaryWorkspaceScreen({super.key});

  @override
  ConsumerState<SummaryWorkspaceScreen> createState() =>
      _SummaryWorkspaceScreenState();
}

class _SummaryWorkspaceScreenState
    extends ConsumerState<SummaryWorkspaceScreen> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isProcessing = false;
  bool _isUploadingFile = false;
  String? _validationError;
  UploadFileInfo? _selectedFile;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
    _focusNode.addListener(() => setState(() {}));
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

  Future<void> _handleSummarizeText() async {
    final text = _textController.text.trim();
    if (text.isEmpty && _selectedFile == null) {
      setState(() {
        _validationError = 'Add text or upload a document first.';
      });
      if (text.isEmpty) _focusNode.requestFocus();
      return;
    }

    if (_selectedFile == null && text.length < 20) {
      setState(() {
        _validationError =
            'Please provide at least 20 characters for meaningful AI synthesis.';
      });
      return;
    }

    setState(() {
      _validationError = null;
      _isProcessing = true;
    });

    if (_selectedFile != null) {
      ref.read(uploadNotifierProvider.notifier).selectFile(_selectedFile!);
      final uploadedDoc = await ref
          .read(uploadNotifierProvider.notifier)
          .startUpload();

      if (mounted && uploadedDoc != null) {
        ref.read(uploadNotifierProvider.notifier).clearSelection();
        setState(() => _isProcessing = false);
        context.pushNamed(
          RouteNames.documentProcessing,
          pathParameters: {'id': uploadedDoc.id},
        );
      } else {
        setState(() => _isProcessing = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to upload document.'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
      return;
    }

    final sourceId = 'text-${DateTime.now().millisecondsSinceEpoch}';
    final source = SummarySource.fromPastedText(id: sourceId, text: text);

    ref.read(summarySourceRegistryProvider.notifier).register(source);
    ref.read(currentSummarySourceProvider.notifier).state = source;

    setState(() => _isProcessing = false);

    if (mounted) {
      context.pushNamed(
        RouteNames.summaryOptions,
        pathParameters: {'id': source.id},
        extra: source,
      );
    }
  }

  Future<void> _handlePickAndUploadFile() async {
    setState(() => _isUploadingFile = true);
    try {
      final pickerResult = await DocumentPickerService.pickDocument(
        allowedExtensions: DocumentPickerService.summarizerExtensions,
        withData: true,
      );

      if (pickerResult.isCancelled) {
        return;
      }

      if (pickerResult.userErrorMessage != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(pickerResult.userErrorMessage!),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }

      if (pickerResult.file != null) {
        setState(() {
          _selectedFile = pickerResult.file;
          _validationError = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingFile = false);
      }
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _buildSelectedFileState() {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.primaryLight,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.description_outlined,
            size: 20,
            color: AppColors.primaryDark,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _selectedFile!.name,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  fontSize: 14,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'Document ready • ${_formatSize(_selectedFile!.sizeBytes)}',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textPrimary.withValues(alpha: 0.85),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: _handlePickAndUploadFile,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              'Replace',
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        InkWell(
          onTap: () => setState(() => _selectedFile = null),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              'Remove',
              style: AppTypography.labelSmall.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w700,
                fontSize: 11.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedLength = ref.watch(selectedSummaryLengthProvider);
    final extractConcepts = ref.watch(extractKeyConceptsProvider);
    final extractFormulas = ref.watch(extractFormulasProvider);
    final extractExamPoints = ref.watch(extractExamPointsProvider);

    final text = _textController.text;
    final words = text.trim().isEmpty
        ? 0
        : text.trim().split(RegExp(r'\s+')).length;

    return AppScaffold(
      backgroundColor: AppColors.primaryDark,
      appBar: AppBar(
        toolbarHeight: 52,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 8.0),
          child: IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: Colors.white,
              size: 24,
            ),
            splashRadius: 24,
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.goNamed(RouteNames.home);
              }
            },
          ),
        ),
        title: Text(
          'Text Summarizer',
          style: AppTypography.titleMedium.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            decoration: const BoxDecoration(color: AppColors.background),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                top: AppSpacing.md,
                bottom: AppSpacing.xxl,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. TOP SECTION: Helper / Intro header
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.md,
                        ),
                        child: Text(
                          'Add your content and generate a clear, focused summary.',
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textPrimary.withValues(
                              alpha: 0.9,
                            ),
                            height: 1.4,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),

                      // 2. MAIN INPUT CARD (Visual focal point)
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: const Icon(
                              Icons.edit_note_rounded,
                              size: 16,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Paste or Type Content',
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _validationError != null
                                ? AppColors.error
                                : (_focusNode.hasFocus
                                      ? AppColors.primary
                                      : AppColors.border),
                            width: _focusNode.hasFocus ? 1.5 : 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _focusNode.hasFocus
                                  ? AppColors.primary.withValues(alpha: 0.08)
                                  : const Color(0xFF17213C).withValues(alpha: 0.03),
                              blurRadius: _focusNode.hasFocus ? 12 : 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm + 4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _textController,
                              focusNode: _focusNode,
                              minLines: 5,
                              maxLines: 9,
                              style: AppTypography.bodyMedium.copyWith(
                                color: AppColors.textPrimary,
                                height: 1.55,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Enter or paste lecture notes, textbook excerpts, study guides, or research...',
                                hintStyle: AppTypography.bodyMedium.copyWith(
                                  color: AppColors.textPrimary.withValues(
                                    alpha: 0.65,
                                  ),
                                  height: 1.5,
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                errorBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                focusedErrorBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Divider(height: 1, color: AppColors.border),
                            const SizedBox(height: AppSpacing.xs + 2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.bar_chart_rounded,
                                      size: 14,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      text.isEmpty
                                          ? 'Start typing or upload a document'
                                          : 'Text ready • ~$words words',
                                      style: AppTypography.bodySmall.copyWith(
                                        color: AppColors.textPrimary.withValues(
                                          alpha: text.isEmpty ? 0.6 : 0.85,
                                        ),
                                        fontSize: 12,
                                        fontWeight: text.isEmpty
                                            ? FontWeight.w500
                                            : FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                if (text.isNotEmpty)
                                  InkWell(
                                    onTap: () {
                                      _textController.clear();
                                      setState(() => _validationError = null);
                                    },
                                    borderRadius: AppSpacing.roundedSm,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 3,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.clear_rounded,
                                            size: 13,
                                            color: AppColors.textPrimary
                                                .withValues(alpha: 0.85),
                                          ),
                                          const SizedBox(width: 3),
                                          Text(
                                            'Clear',
                                            style: AppTypography.labelSmall
                                                .copyWith(
                                                  color: AppColors.textPrimary
                                                      .withValues(alpha: 0.85),
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 11.5,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (_validationError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, left: 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 14,
                                color: AppColors.error,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _validationError!,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // 3. UPLOAD DOCUMENT SECTION
                      const SizedBox(height: AppSpacing.sm),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _isUploadingFile || _selectedFile != null
                              ? null
                              : _handlePickAndUploadFile,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 16,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.border,
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF17213C,
                                  ).withValues(alpha: 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: _selectedFile != null
                                ? _buildSelectedFileState()
                                : Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: const BoxDecoration(
                                          color: AppColors.primaryLight,
                                          shape: BoxShape.circle,
                                        ),
                                        child: _isUploadingFile
                                            ? const Center(
                                                child: SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2.0,
                                                        color: AppColors
                                                            .primaryDark,
                                                      ),
                                                ),
                                              )
                                            : const Icon(
                                                Icons.cloud_upload_outlined,
                                                size: 20,
                                                color: AppColors.primaryDark,
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Upload Document',
                                              style: AppTypography.titleSmall
                                                  .copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textPrimary,
                                                    fontSize: 14,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'PDF, DOCX, TXT • Max 50MB',
                                              style: AppTypography.bodySmall
                                                  .copyWith(
                                                    color: AppColors.textPrimary
                                                        .withValues(alpha: 0.8),
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceSubtle,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        child: Text(
                                          'Browse Files',
                                          style: AppTypography.labelSmall
                                              .copyWith(
                                                color: AppColors.primaryDark,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 11.5,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),

                      const SizedBox(height: AppSpacing.md),

                      // 4. SUMMARY LENGTH SECTION
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              size: 15,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Summary Length',
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '• Target depth',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.textPrimary.withValues(
                                alpha: 0.85,
                              ),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            _buildLengthOption(
                              label: 'Short (TL;DR)',
                              value: SummaryLength.short,
                              isSelected: selectedLength == SummaryLength.short,
                            ),
                            Container(width: 1, color: AppColors.border),
                            _buildLengthOption(
                              label: 'Medium',
                              value: SummaryLength.medium,
                              isSelected:
                                  selectedLength == SummaryLength.medium,
                            ),
                            Container(width: 1, color: AppColors.border),
                            _buildLengthOption(
                              label: 'In-Depth',
                              value: SummaryLength.long,
                              isSelected: selectedLength == SummaryLength.long,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.md),

                      // 5. FOCUS & CONCEPTS EXTRACTION SECTION
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 15,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Focus & Concepts Extraction',
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Select key areas for the AI to emphasize:',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textPrimary.withValues(alpha: 0.85),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 10),

                      Column(
                        children: [
                          _buildConceptCard(
                            title: 'Key Definitions',
                            icon: Icons.menu_book_rounded,
                            isSelected: extractConcepts,
                            onTap: () =>
                                ref
                                        .read(
                                          extractKeyConceptsProvider.notifier,
                                        )
                                        .state =
                                    !extractConcepts,
                          ),
                          const SizedBox(height: 8),
                          _buildConceptCard(
                            title: 'Formulas & Math',
                            icon: Icons.calculate_outlined,
                            isSelected: extractFormulas,
                            onTap: () =>
                                ref
                                        .read(extractFormulasProvider.notifier)
                                        .state =
                                    !extractFormulas,
                          ),
                          const SizedBox(height: 8),
                          _buildConceptCard(
                            title: 'Exam High-Yield Points',
                            icon: Icons.crisis_alert_rounded,
                            isSelected: extractExamPoints,
                            onTap: () =>
                                ref
                                        .read(
                                          extractExamPointsProvider.notifier,
                                        )
                                        .state =
                                    !extractExamPoints,
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.md + 2),

                      // 6. GENERATE SUMMARY BUTTON (Main CTA)
                      AppButton(
                        label: _isProcessing
                            ? 'Generating...'
                            : 'Generate Summary',
                        icon: _isProcessing ? null : Icons.auto_awesome_rounded,
                        height: 52.0,
                        backgroundColor: AppColors.primaryDark,
                        textColor: Colors.white,
                        isLoading: _isProcessing,
                        onPressed: _handleSummarizeText,
                      ),

                      const SizedBox(height: AppSpacing.xl),
                      Divider(
                        height: 1,
                        color: AppColors.border.withValues(alpha: 0.8),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // 7. RECENT SUMMARIES SECTION
                      const RecentSummariesSection(),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLengthOption({
    required String label,
    required SummaryLength value,
    required bool isSelected,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          ref.read(selectedSummaryLengthProvider.notifier).state = value;
        },
        child: Container(
          color: Colors.transparent, // to catch taps
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (isSelected)
                Padding(
                  padding: const EdgeInsets.all(2.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primaryDark,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryDark.withValues(alpha: 0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (isSelected) ...[
                    const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSelected
                            ? Colors.white
                            : AppColors.textPrimary.withValues(alpha: 0.85),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConceptCard({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryTint : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected
                    ? AppColors.primaryDark
                    : AppColors.textPrimary.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected
                        ? AppColors.primaryDark
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: AppColors.primary,
                )
              else
                Icon(
                  Icons.add_circle_outline_rounded,
                  size: 20,
                  color: AppColors.textPrimary.withValues(alpha: 0.4),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
