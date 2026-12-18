import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/services/document_picker_service.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../dashboard/presentation/widgets/recent_summaries_section.dart';
import '../../../documents/domain/models/upload_file_info.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../providers/summary_provider.dart';

/// Single, unified Text Summarizer screen in Summarize AI.
/// Provides a unified, executive-grade workflow:
/// 1. Paste / Type Content (multiline text input)
/// 2. Upload Document (PDF, PPTX, DOCX, TXT with attached state)
/// 3. Unified Summary Length (Short, Medium, Detailed)
/// 4. Focus & Concepts Extraction (Key Definitions, Formulas & Math, Exam High-Yield Points, Simple Explanation, Step-by-Step Explanation)
/// 5. Sticky Bottom Primary CTA (Generates summary directly)
/// 6. Recent Summaries list
class SummaryWorkspaceScreen extends ConsumerStatefulWidget {
  final UploadFileInfo? initialFile;
  final String? initialText;
  final String? initialDocumentId;
  final SummarySource? initialSource;

  const SummaryWorkspaceScreen({
    super.key,
    this.initialFile,
    this.initialText,
    this.initialDocumentId,
    this.initialSource,
  });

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

    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      _textController.text = widget.initialText!;
    }

    if (widget.initialFile != null) {
      _selectedFile = widget.initialFile;
    } else if (widget.initialSource != null) {
      if (widget.initialSource!.isDocument) {
        final name =
            widget.initialSource!.fileName ?? widget.initialSource!.title;
        final rawBytes = widget.initialSource!.fileBytes;
        final sizeBytes = widget.initialSource!.characterCount > 0
            ? widget.initialSource!.characterCount
            : (rawBytes?.length ?? 1024);
        _selectedFile = UploadFileInfo.fromSelection(
          name: name,
          sizeBytes: sizeBytes,
          bytes: rawBytes,
        ).copyWith(extractedText: widget.initialSource!.rawText);
      } else {
        _textController.text =
            widget.initialSource!.rawText ?? widget.initialSource!.title;
      }
    }

    _textController.addListener(_onTextChanged);
    _focusNode.addListener(() => setState(() {}));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Ensure all 5 focus options start unselected by default
        ref.read(extractKeyConceptsProvider.notifier).state = false;
        ref.read(extractFormulasProvider.notifier).state = false;
        ref.read(extractExamPointsProvider.notifier).state = false;
        ref.read(extractSimpleExplanationProvider.notifier).state = false;
        ref.read(extractStepByStepExplanationProvider.notifier).state = false;
        ref.read(autoGenerateFlashcardsNotificationProvider.notifier).state =
            false;

        // If an initial document ID was passed, resolve from registry or document details
        if (_selectedFile == null && widget.initialDocumentId != null) {
          final registered = ref.read(
            summarySourceRegistryProvider,
          )[widget.initialDocumentId];
          if (registered != null && registered.isDocument) {
            final name = registered.fileName ?? registered.title;
            final rawBytes = registered.fileBytes;
            final sizeBytes = registered.characterCount > 0
                ? registered.characterCount
                : (rawBytes?.length ?? 1024);
            setState(() {
              _selectedFile = UploadFileInfo.fromSelection(
                name: name,
                sizeBytes: sizeBytes,
                bytes: rawBytes,
              ).copyWith(extractedText: registered.rawText);
            });
          } else {
            final doc = ref
                .read(documentDetailsProvider(widget.initialDocumentId!))
                .valueOrNull;
            if (doc != null) {
              setState(() {
                _selectedFile = UploadFileInfo.fromSelection(
                  name: doc.title,
                  sizeBytes: doc.sizeBytes > 0 ? doc.sizeBytes : 1024,
                ).copyWith(extractedText: doc.extractedText);
              });
            }
          }
        }
      }
    });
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
    if (_isProcessing ||
        ref.read(summaryGenerationNotifierProvider).isLoading) {
      return;
    }
    final text = _textController.text.trim();
    if (text.isEmpty && _selectedFile == null) {
      setState(() {
        _validationError = 'Add text or upload a document first.';
      });
      if (text.isEmpty) _focusNode.requestFocus();
      return;
    }

    final isUrl =
        (text.startsWith('http://') || text.startsWith('https://')) &&
        !text.contains('\n') &&
        !text.contains(' ');

    final file = _selectedFile;
    if (file != null &&
        (file.bytes?.isEmpty ?? true) &&
        (file.extractedText?.trim().isEmpty ?? true)) {
      setState(() {
        _validationError = 'This document is empty or could not be read.';
      });
      return;
    }

    if (_selectedFile == null && !isUrl) {
      final words = text
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
      if (words < 30) {
        setState(() {
          _validationError =
              'Please provide at least 30 words for grounded AI synthesis (currently $words words).';
        });
        return;
      }
    }

    setState(() {
      _validationError = null;
      _isProcessing = true;
    });

    final SummarySource source;
    final List<int>? fileBytes;
    final String? fileName;
    final String? rawText;
    final String? webUrl;

    if (_selectedFile != null) {
      final sourceId = 'file-${DateTime.now().millisecondsSinceEpoch}';
      fileBytes = _selectedFile!.bytes;
      fileName = _selectedFile!.name;
      rawText = _selectedFile!.extractedText;
      webUrl = null;
      source = SummarySource(
        id: sourceId,
        type: SummarySourceType.document,
        title: _selectedFile!.name,
        rawText: _selectedFile!.extractedText,
        characterCount: _selectedFile!.sizeBytes,
        wordCount: (_selectedFile!.extractedText ?? '')
            .split(RegExp(r'\s+'))
            .where((w) => w.isNotEmpty)
            .length,
        fileBytes: _selectedFile!.bytes,
        fileName: _selectedFile!.name,
        formattedSize: _selectedFile!.formattedSize,
        createdAt: DateTime.now(),
      );
    } else if (isUrl) {
      final sourceId = 'text-${DateTime.now().millisecondsSinceEpoch}';
      fileBytes = null;
      fileName = null;
      rawText = text;
      webUrl = text;
      source = SummarySource(
        id: sourceId,
        type: SummarySourceType.pastedText,
        title: text,
        rawText: text,
        characterCount: text.length,
        wordCount: 1,
        webUrl: text,
        createdAt: DateTime.now(),
      );
    } else {
      final sourceId = 'text-${DateTime.now().millisecondsSinceEpoch}';
      fileBytes = null;
      fileName = null;
      rawText = text;
      webUrl = null;
      source = SummarySource.fromPastedText(id: sourceId, text: text);
    }

    ref.read(summarySourceRegistryProvider.notifier).register(source);
    ref.read(currentSummarySourceProvider.notifier).state = source;

    // Collect selected focus areas & options
    final selectedLength = ref.read(selectedSummaryLengthProvider);
    final selectedDifficulty = ref.read(selectedStudyDifficultyProvider);
    final SummaryType effectiveType = selectedLength == SummaryLength.short
        ? SummaryType.shortSummary
        : selectedLength == SummaryLength.long
        ? SummaryType.detailedSummary
        : SummaryType.studyNotes;
    final extractConcepts = ref.read(extractKeyConceptsProvider);
    final extractFormulas = ref.read(extractFormulasProvider);
    final extractExamPoints = ref.read(extractExamPointsProvider);
    final extractSimpleExplanation = ref.read(extractSimpleExplanationProvider);
    final extractStepByStepExplanation = ref.read(
      extractStepByStepExplanationProvider,
    );

    final List<String> focusList = [];
    if (extractConcepts) focusList.add('key_definitions');
    if (extractFormulas) focusList.add('formulas_math');
    if (extractExamPoints) focusList.add('exam_high_yield');
    if (extractSimpleExplanation) {
      focusList.add('simple_explanation');
    }
    if (extractStepByStepExplanation) {
      focusList.add('step_by_step');
    }

    final summary = await ref
        .read(summaryGenerationNotifierProvider.notifier)
        .generate(
          documentId: source.id,
          documentTitle: source.title,
          type: effectiveType,
          length: selectedLength,
          difficulty: selectedDifficulty,
          sourceType: source.type,
          rawText: rawText,
          fileBytes: fileBytes,
          fileName: fileName,
          webUrl: webUrl,
          focusOptions: focusList,
        );

    if (mounted) {
      setState(() => _isProcessing = false);

      if (summary != null) {
        ref
            .read(summarySourceRegistryProvider.notifier)
            .register(source, summaryId: summary.id);
        context.pushNamed(
          RouteNames.generatedSummary,
          pathParameters: {'id': summary.id},
          extra: source,
        );
      } else {
        final err = ref.read(summaryGenerationNotifierProvider).error;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              err ??
                  'Failed to generate summary. Please check input text or file.',
            ),
            backgroundColor: AppColors.of(context).error,
          ),
        );
      }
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
              backgroundColor: AppColors.of(context).error,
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
          decoration: BoxDecoration(
            color: AppColors.of(context).tintedSurface(const Color(0xFFEBF1E3)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.description_outlined,
            size: 20,
            color: AppColors.of(context).foreground(const Color(0xFF344C18)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _selectedFile!.name,
                style: AppTypography.of(context).titleSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(
                    context,
                  ).foreground(const Color(0xFF182012)),
                  fontSize: 14,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'Document ready • ${_formatSize(_selectedFile!.sizeBytes)}',
                style: AppTypography.of(context).bodySmall!.copyWith(
                  color: AppColors.of(
                    context,
                  ).foreground(const Color(0xFF4A5542)),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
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
            padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Text(
              'Replace',
              style: TextStyle(
                color: AppColors.of(
                  context,
                ).foreground(const Color(0xFF344C18)),
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Container(
          decoration: BoxDecoration(
            color: AppColors.of(context).tintedSurface(const Color(0xFFF3F5EE)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppColors.of(context).outline(const Color(0xFFDCE3D3)),
            ),
          ),
          child: InkWell(
            onTap: () => setState(() => _selectedFile = null),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.close_rounded,
                    size: 13,
                    color: AppColors.of(
                      context,
                    ).foreground(const Color(0xFF4A5542)),
                  ),
                  SizedBox(width: 3),
                  Text(
                    'Remove',
                    style: TextStyle(
                      color: AppColors.of(
                        context,
                      ).foreground(const Color(0xFF4A5542)),
                      fontWeight: FontWeight.w600,
                      fontSize: 11.5,
                    ),
                  ),
                ],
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
    final selectedDifficulty = ref.watch(selectedStudyDifficultyProvider);
    final extractConcepts = ref.watch(extractKeyConceptsProvider);
    final extractFormulas = ref.watch(extractFormulasProvider);
    final extractExamPoints = ref.watch(extractExamPointsProvider);
    final extractSimpleExplanation = ref.watch(
      extractSimpleExplanationProvider,
    );
    final extractStepByStepExplanation = ref.watch(
      extractStepByStepExplanationProvider,
    );

    final text = _textController.text;
    final words = text.trim().isEmpty
        ? 0
        : text.trim().split(RegExp(r'\s+')).length;

    return AppScaffold(
      backgroundColor: AppColors.of(
        context,
      ).tintedSurface(const Color(0xFFF3F5EE)),
      appBar: const AppTransparentAppBar(
        title: 'Text Summarizer',
        fallbackRouteName: RouteNames.home,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.of(context).surface,
          border: Border(
            top: BorderSide(
              color: AppColors.of(context).outline(const Color(0xFFDCE3D3)),
              width: 1,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x0D17213C),
              blurRadius: 10,
              offset: Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 12.0,
            ),
            child: Center(
              heightFactor: 1.0,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: AppButton(
                  label: _isProcessing
                      ? 'Generating with AI...'
                      : 'Generate Summary',
                  icon: _isProcessing ? null : Icons.auto_awesome_rounded,
                  height: 50.0,
                  backgroundColor: const Color(0xFF344C18),
                  textColor: Colors.white,
                  isLoading: _isProcessing,
                  onPressed: _handleSummarizeText,
                ),
              ),
            ),
          ),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(
            left: 16.0,
            right: 16.0,
            top: 12.0,
            bottom: 96.0,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Subtitle
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Add text or upload a document to generate a focused summary.',
                    style: AppTypography.of(context).bodyMedium!.copyWith(
                      color: AppColors.of(
                        context,
                      ).foreground(const Color(0xFF4A5542)),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),

                // 1. INPUT SOURCE SECTION: Paste or Type Content Card
                _buildCardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.of(
                                context,
                              ).tintedSurface(const Color(0xFFEBF1E3)),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              Icons.edit_note_rounded,
                              size: 16,
                              color: AppColors.of(
                                context,
                              ).foreground(const Color(0xFF344C18)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Paste or Type Content',
                            style: AppTypography.of(context).titleSmall!
                                .copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.of(
                                    context,
                                  ).foreground(const Color(0xFF182012)),
                                  fontSize: 14.5,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _textController,
                        focusNode: _focusNode,
                        minLines: 5,
                        maxLines: 9,
                        style: AppTypography.of(context).bodyMedium!.copyWith(
                          color: AppColors.of(
                            context,
                          ).foreground(const Color(0xFF182012)),
                          height: 1.55,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'Enter or paste lecture notes, textbook excerpts, study guides, or research...',
                          hintStyle: AppTypography.of(context).bodyMedium!
                              .copyWith(
                                color: AppColors.of(context)
                                    .foreground(const Color(0xFF4A5542))
                                    .withValues(alpha: 0.65),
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
                      const SizedBox(height: 12),
                      Divider(
                        height: 1,
                        color: AppColors.of(
                          context,
                        ).outline(const Color(0xFFDCE3D3)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.bar_chart_rounded,
                                size: 14,
                                color: AppColors.of(
                                  context,
                                ).foreground(const Color(0xFF4A5542)),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                text.isEmpty
                                    ? 'Start typing or upload a document'
                                    : 'Text ready • ~$words words',
                                style: AppTypography.of(context).bodySmall!
                                    .copyWith(
                                      color: text.isEmpty
                                          ? AppColors.of(context)
                                                .foreground(
                                                  const Color(0xFF4A5542),
                                                )
                                                .withValues(alpha: 0.75)
                                          : AppColors.of(context).foreground(
                                              const Color(0xFF182012),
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
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.clear_rounded,
                                      size: 13,
                                      color: AppColors.of(
                                        context,
                                      ).foreground(const Color(0xFF4A5542)),
                                    ),
                                    SizedBox(width: 3),
                                    Text(
                                      'Clear',
                                      style: TextStyle(
                                        color: AppColors.of(
                                          context,
                                        ).foreground(const Color(0xFF4A5542)),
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
                        Icon(
                          Icons.error_outline_rounded,
                          size: 14,
                          color: AppColors.of(context).error,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _validationError!,
                            style: TextStyle(
                              color: AppColors.of(context).error,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 16),

                // Upload Document Card
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _isUploadingFile || _selectedFile != null
                        ? null
                        : _handlePickAndUploadFile,
                    borderRadius: BorderRadius.circular(16),
                    child: _buildCardContainer(
                      child: _selectedFile != null
                          ? _buildSelectedFileState()
                          : Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.of(
                                      context,
                                    ).tintedSurface(const Color(0xFFEBF1E3)),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: _isUploadingFile
                                      ? Center(
                                          child: SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.0,
                                              color: AppColors.of(context)
                                                  .foreground(
                                                    const Color(0xFF344C18),
                                                  ),
                                            ),
                                          ),
                                        )
                                      : Icon(
                                          Icons.cloud_upload_outlined,
                                          size: 20,
                                          color: AppColors.of(
                                            context,
                                          ).foreground(const Color(0xFF344C18)),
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
                                        style: AppTypography.of(context)
                                            .titleSmall!
                                            .copyWith(
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.of(context)
                                                  .foreground(
                                                    const Color(0xFF182012),
                                                  ),
                                              fontSize: 14,
                                            ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'PDF, PPTX, DOCX, TXT • Max 50MB',
                                        style: TextStyle(
                                          color: AppColors.of(
                                            context,
                                          ).foreground(const Color(0xFF4A5542)),
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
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
                                    color: AppColors.of(
                                      context,
                                    ).tintedSurface(const Color(0xFFF3F5EE)),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.of(
                                        context,
                                      ).outline(const Color(0xFFDCE3D3)),
                                    ),
                                  ),
                                  child: Text(
                                    'Browse Files',
                                    style: TextStyle(
                                      color: AppColors.of(
                                        context,
                                      ).foreground(const Color(0xFF344C18)),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 2. UNIFIED SUMMARY LENGTH SECTION
                _buildCardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.of(
                                context,
                              ).tintedSurface(const Color(0xFFEBF1E3)),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              Icons.tune_rounded,
                              size: 15,
                              color: AppColors.of(
                                context,
                              ).foreground(const Color(0xFF344C18)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Summary Length',
                            style: AppTypography.of(context).titleSmall!
                                .copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.of(
                                    context,
                                  ).foreground(const Color(0xFF182012)),
                                  fontSize: 15,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Scales automatically with your document's length",
                        style: TextStyle(
                          color: AppColors.of(
                            context,
                          ).foreground(const Color(0xFF4A5542)),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 46,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppColors.of(
                            context,
                          ).tintedSurface(const Color(0xFFF3F5EE)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.of(
                              context,
                            ).outline(const Color(0xFFDCE3D3)),
                          ),
                        ),
                        child: Row(
                          children: [
                            _buildLengthPill(
                              label: 'Short',
                              value: SummaryLength.short,
                              isSelected: selectedLength == SummaryLength.short,
                            ),
                            _buildLengthPill(
                              label: 'Medium',
                              value: SummaryLength.medium,
                              isSelected:
                                  selectedLength == SummaryLength.medium,
                            ),
                            _buildLengthPill(
                              label: 'Detailed',
                              value: SummaryLength.long,
                              isSelected: selectedLength == SummaryLength.long,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 2B. DIFFICULTY LEVEL SECTION
                _buildCardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.of(
                                context,
                              ).tintedSurface(const Color(0xFFEBF1E3)),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              Icons.school_rounded,
                              size: 15,
                              color: AppColors.of(
                                context,
                              ).foreground(const Color(0xFF344C18)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Difficulty Level',
                            style: TextStyle(
                              color: AppColors.of(
                                context,
                              ).foreground(const Color(0xFF182012)),
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selectedDifficulty == StudyDifficulty.beginner
                            ? 'Simple, everyday language and accessible analogies'
                            : selectedDifficulty == StudyDifficulty.advanced
                            ? 'Rigorous academic terminology and technical depth'
                            : 'Balanced academic clarity and standard exam definitions',
                        style: TextStyle(
                          color: AppColors.of(
                            context,
                          ).foreground(const Color(0xFF4A5542)),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 46,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppColors.of(
                            context,
                          ).tintedSurface(const Color(0xFFF3F5EE)),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.of(
                              context,
                            ).outline(const Color(0xFFDCE3D3)),
                          ),
                        ),
                        child: Row(
                          children: [
                            _buildDifficultyPill(
                              label: 'Beginner',
                              value: StudyDifficulty.beginner,
                              isSelected:
                                  selectedDifficulty ==
                                  StudyDifficulty.beginner,
                            ),
                            _buildDifficultyPill(
                              label: 'Intermediate',
                              value: StudyDifficulty.intermediate,
                              isSelected:
                                  selectedDifficulty ==
                                  StudyDifficulty.intermediate,
                            ),
                            _buildDifficultyPill(
                              label: 'Advanced',
                              value: StudyDifficulty.advanced,
                              isSelected:
                                  selectedDifficulty ==
                                  StudyDifficulty.advanced,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 3. FOCUS & CONCEPTS EXTRACTION SECTION
                _buildCardContainer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.of(
                                context,
                              ).tintedSurface(const Color(0xFFEBF1E3)),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              Icons.auto_awesome_rounded,
                              size: 15,
                              color: AppColors.of(
                                context,
                              ).foreground(const Color(0xFF344C18)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Focus & Concepts Extraction',
                            style: AppTypography.of(context).titleSmall!
                                .copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.of(
                                    context,
                                  ).foreground(const Color(0xFF182012)),
                                  fontSize: 15,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Select key areas for the AI to emphasize:',
                        style: TextStyle(
                          color: AppColors.of(
                            context,
                          ).foreground(const Color(0xFF4A5542)),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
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
                          const SizedBox(height: 8),
                          _buildConceptCard(
                            title: 'Simple Explanation (Plain English)',
                            icon: Icons.lightbulb_outline_rounded,
                            isSelected: extractSimpleExplanation,
                            onTap: () =>
                                ref
                                        .read(
                                          extractSimpleExplanationProvider
                                              .notifier,
                                        )
                                        .state =
                                    !extractSimpleExplanation,
                          ),
                          const SizedBox(height: 8),
                          _buildConceptCard(
                            title: 'Step-by-Step Explanation',
                            icon: Icons.format_list_numbered_rounded,
                            isSelected: extractStepByStepExplanation,
                            onTap: () =>
                                ref
                                        .read(
                                          extractStepByStepExplanationProvider
                                              .notifier,
                                        )
                                        .state =
                                    !extractStepByStepExplanation,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Recent Summaries Section
                const RecentSummariesSection(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardContainer({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: AppColors.of(context).tintedSurface(const Color(0xFFFFFFFF)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.of(context).outline(const Color(0xFFDCE3D3)),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF17213C).withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildLengthPill({
    required String label,
    required SummaryLength value,
    required bool isSelected,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          ref.read(selectedSummaryLengthProvider.notifier).state = value;
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF344C18) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF344C18).withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : AppColors.of(context).foreground(const Color(0xFF4A5542)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDifficultyPill({
    required String label,
    required StudyDifficulty value,
    required bool isSelected,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          ref.read(selectedStudyDifficultyProvider.notifier).state = value;
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF344C18) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF344C18).withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected
                  ? Colors.white
                  : AppColors.of(context).foreground(const Color(0xFF4A5542)),
            ),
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
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.of(context).tintedSurface(const Color(0xFFEBF1E3))
                : AppColors.of(context).tintedSurface(const Color(0xFFFFFFFF)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF344C18)
                  : const Color(0xFFDCE3D3),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected
                    ? AppColors.of(context).foreground(const Color(0xFF344C18))
                    : AppColors.of(context).foreground(const Color(0xFF4A5542)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected
                        ? AppColors.of(
                            context,
                          ).foreground(const Color(0xFF344C18))
                        : AppColors.of(
                            context,
                          ).foreground(const Color(0xFF182012)),
                  ),
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: AppColors.of(
                    context,
                  ).foreground(const Color(0xFF344C18)),
                )
              else
                Icon(
                  Icons.add_circle_outline_rounded,
                  size: 20,
                  color: AppColors.of(
                    context,
                  ).foreground(const Color(0xFF4A5542)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
