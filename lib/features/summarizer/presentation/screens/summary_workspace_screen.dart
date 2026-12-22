import '../../../../core/widgets/app_feedback.dart';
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
import 'summary_focus_screen.dart';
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
  String? _storedDocumentId;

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
        if (RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(widget.initialSource!.id)) {
          _storedDocumentId = widget.initialSource!.id;
        }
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

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        // Ensure all 5 focus options start unselected by default
        ref.read(extractKeyConceptsProvider.notifier).state = false;
        ref.read(extractFormulasProvider.notifier).state = false;
        ref.read(extractExamPointsProvider.notifier).state = false;
        ref.read(extractSimpleExplanationProvider.notifier).state = false;
        ref.read(extractStepByStepExplanationProvider.notifier).state = false;
        ref.read(autoGenerateFlashcardsNotificationProvider.notifier).state =
            false;

        if (widget.initialDocumentId != null && widget.initialFile == null) {
          try {
            final id = widget.initialDocumentId!;
            final registered = ref.read(summarySourceRegistryProvider)[id];
            final source = registered ?? widget.initialSource;
            if (source != null && source.isDocument) {
              if (!mounted) return;
              setState(() {
                _storedDocumentId = id;
                _selectedFile = UploadFileInfo.fromSelection(
                  name: source.fileName ?? source.title,
                  sizeBytes: source.characterCount,
                  bytes: source.fileBytes,
                ).copyWith(extractedText: source.rawText);
              });
            } else {
              final doc = await ref.read(documentDetailsProvider(id).future);
              if (!mounted || doc == null || _selectedFile != null) return;
              setState(() {
                _storedDocumentId = doc.id;
                _selectedFile = UploadFileInfo.fromSelection(
                  name: doc.title,
                  sizeBytes: doc.sizeBytes,
                ).copyWith(extractedText: doc.extractedText);
              });
            }
          } catch (_) {
            if (mounted && _selectedFile == null) {
              setState(
                () => _validationError =
                    'Could not open the document. Upload it to continue.',
              );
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
    if (_isUploadingFile ||
        _isProcessing ||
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
        _storedDocumentId == null &&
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
      final sourceId =
          _storedDocumentId ?? 'file-${DateTime.now().millisecondsSinceEpoch}';
      fileBytes = _storedDocumentId == null ? _selectedFile!.bytes : null;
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
        if (_selectedFile != null) _storedDocumentId = summary.documentId;
        ref
            .read(summarySourceRegistryProvider.notifier)
            .register(
              source.copyWith(id: summary.documentId),
              summaryId: summary.id,
            );
        context.pushNamed(
          RouteNames.generatedSummary,
          pathParameters: {'id': summary.id},
          extra: source.copyWith(id: summary.documentId),
        );
      } else {
        final err = ref.read(summaryGenerationNotifierProvider).error;
        ScaffoldMessenger.of(context).showFeedback(
          err ?? 'Failed to generate summary. Please check input text or file.',
          tone: FeedbackTone.error,
          action: SnackBarAction(
            label: 'Retry',
            onPressed: _handleSummarizeText,
          ),
        );
      }
    }
  }

  Future<void> _handlePickAndUploadFile() async {
    if (_isUploadingFile || _isProcessing) return;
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
          ScaffoldMessenger.of(context).showFeedback(
            pickerResult.userErrorMessage!,
            tone: FeedbackTone.error,
          );
        }
        return;
      }

      if (mounted && pickerResult.file != null) {
        setState(() {
          _selectedFile = pickerResult.file;
          _storedDocumentId = null;
          _validationError = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingFile = false);
      }
    }
  }

  List<StateProvider<bool>> get _focusProviders => [
    extractKeyConceptsProvider,
    extractFormulasProvider,
    extractExamPointsProvider,
    extractSimpleExplanationProvider,
    extractStepByStepExplanationProvider,
  ];

  Future<void> _openFocus() async {
    _focusNode.unfocus();
    final initial = _focusProviders
        .map((provider) => ref.read(provider))
        .toList();
    final result = await Navigator.of(context).push<List<bool>>(
      MaterialPageRoute(builder: (_) => SummaryFocusScreen(initial: initial)),
    );
    if (!mounted || result == null) return;
    for (var i = 0; i < result.length; i++) {
      ref.read(_focusProviders[i].notifier).state = result[i];
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final length = ref.watch(selectedSummaryLengthProvider);
    final difficulty = ref.watch(selectedStudyDifficultyProvider);
    final count = _focusProviders
        .where((provider) => ref.watch(provider))
        .length;
    final file = _selectedFile;
    final text = file == null ? _textController.text : file.extractedText;
    final words = (text ?? '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .length;
    final busy = _isProcessing || _isUploadingFile;
    final accent = colors.primaryDarkAccent;
    final inputHeight = (MediaQuery.sizeOf(context).width * .63)
        .clamp(200.0, 260.0)
        .toDouble();
    final headingStyle = type.titleLarge?.copyWith(fontSize: 20);
    final muted = colors.textTertiary;

    return AppScaffold(
      backgroundColor: colors.surface,
      appBar: AppTransparentAppBar(
        title: 'Text Summarizer',
        iconColor: colors.textPrimary,
        titleTextStyle: type.titleLarge?.copyWith(fontSize: 19),
        fallbackRouteName: RouteNames.home,
        actions: [
          IconButton(
            tooltip: 'Summary history',
            icon: const Icon(Icons.history_rounded),
            color: colors.textPrimary,
            onPressed: busy
                ? null
                : () => context.pushNamed(RouteNames.summaryHistory),
          ),
        ],
      ),
      bottomNavigationBar: _SummaryFooter(
        label: _isProcessing ? 'Generating summary…' : 'Generate summary',
        icon: Icons.auto_awesome_outlined,
        loading: _isProcessing,
        onPressed: busy ? null : _handleSummarizeText,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Add your content',
                  style: type.headlineMedium?.copyWith(
                    fontSize: 22,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border.all(color: colors.border),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (file == null)
                        SizedBox(
                          height: inputHeight,
                          child: TextField(
                            controller: _textController,
                            focusNode: _focusNode,
                            enabled: !busy,
                            expands: true,
                            minLines: null,
                            maxLines: null,
                            textAlignVertical: TextAlignVertical.top,
                            style: type.bodyLarge,
                            keyboardType: TextInputType.multiline,
                            decoration: InputDecoration(
                              hintText: 'Paste or type your text here...',
                              hintStyle: type.bodyLarge?.copyWith(color: muted),
                              contentPadding: const EdgeInsets.all(15),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              suffixIcon: _textController.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear',
                                      onPressed: busy
                                          ? null
                                          : _textController.clear,
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(file.name, style: type.titleMedium),
                              const SizedBox(height: 6),
                              Text(file.formattedSize, style: type.bodySmall),
                              if (_textController.text.trim().isNotEmpty)
                                Text(
                                  'Your text draft is kept separately. Remove the document to use it.',
                                  style: type.bodySmall,
                                ),
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => setState(() {
                                        _selectedFile = null;
                                        _storedDocumentId = null;
                                        _validationError = null;
                                      }),
                                child: const Text('Remove'),
                              ),
                            ],
                          ),
                        ),
                      Divider(
                        height: 1,
                        color: colors.border,
                        indent: 15,
                        endIndent: 15,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton.icon(
                                  onPressed: busy
                                      ? null
                                      : _handlePickAndUploadFile,
                                  icon: Icon(
                                    Icons.description_outlined,
                                    color: accent,
                                    size: 22,
                                  ),
                                  label: Text(
                                    file == null
                                        ? 'Upload document'
                                        : 'Replace',
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: colors.textPrimary,
                                    textStyle: type.bodyMedium?.copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 44),
                                  ),
                                ),
                              ),
                            ),
                            Text(
                              file != null && text == null
                                  ? 'Not extracted'
                                  : '$words words',
                              style: type.bodyMedium?.copyWith(color: muted),
                            ),
                            const SizedBox(width: 5),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'PDF, PPTX, DOCX, TXT · Up to 50 MB',
                  style: type.bodySmall?.copyWith(color: muted),
                ),
                if (_validationError case final error?) ...[
                  const SizedBox(height: 8),
                  Text(
                    error,
                    style: type.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
                const SizedBox(height: 26),
                Text('Summary length', style: headingStyle),
                const SizedBox(height: 12),
                _segments(
                  [
                    SummaryLength.short,
                    SummaryLength.medium,
                    SummaryLength.long,
                  ],
                  length,
                  (v) => v == SummaryLength.long ? 'Detailed' : v.label,
                  (v) =>
                      ref.read(selectedSummaryLengthProvider.notifier).state =
                          v,
                  busy,
                ),
                const SizedBox(height: 26),
                Text('Difficulty level', style: headingStyle),
                const SizedBox(height: 12),
                _segments(
                  StudyDifficulty.values,
                  difficulty,
                  (v) => v.label,
                  (v) =>
                      ref.read(selectedStudyDifficultyProvider.notifier).state =
                          v,
                  busy,
                ),
                const SizedBox(height: 28),
                Material(
                  color: colors.surface,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: colors.border),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    minTileHeight: 48,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 15),
                    minLeadingWidth: 24,
                    horizontalTitleGap: 14,
                    leading: Icon(Icons.tune_rounded, color: accent),
                    title: Text(
                      'Focus & concepts',
                      style: type.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          count == 0 ? 'Optional' : '$count selected',
                          style: type.bodyMedium?.copyWith(color: muted),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: colors.textPrimary,
                        ),
                      ],
                    ),
                    onTap: busy ? null : _openFocus,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _segments<T>(
    List<T> options,
    T selected,
    String Function(T) label,
    ValueChanged<T> onSelect,
    bool busy,
  ) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          children: [
            for (final option in options)
              Expanded(
                child: Semantics(
                  selected: option == selected,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: busy ? null : () => onSelect(option),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 44),
                      decoration: BoxDecoration(
                        color: option == selected
                            ? colors.primaryDarkAccent
                            : null,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        label(option),
                        textAlign: TextAlign.center,
                        style: type.labelLarge?.copyWith(
                          color: option == selected
                              ? (colors.isDark
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Colors.white)
                              : colors.textPrimary,
                          fontSize: 15,
                          fontWeight: option == selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SummaryFooter extends StatelessWidget {
  const _SummaryFooter({
    required this.label,
    required this.onPressed,
    required this.icon,
    this.loading = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 752),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: AppButton(
                label: label,
                icon: icon,
                isLoading: loading,
                height: 52,
                backgroundColor: colors.primaryDarkAccent,
                textColor: colors.isDark
                    ? Theme.of(context).colorScheme.onPrimary
                    : Colors.white,
                onPressed: onPressed,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
