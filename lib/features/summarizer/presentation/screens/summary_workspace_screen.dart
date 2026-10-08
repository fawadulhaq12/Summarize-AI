import 'package:file_picker/file_picker.dart';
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
/// Relocates the full paste & upload experience away from the Home page.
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
  int _selectedModeIndex = 0; // 0 = Paste Text, 1 = Upload File
  bool _isProcessing = false;
  String? _validationError;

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

  Future<void> _handleSummarizeText() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      setState(() {
        _validationError = 'Please enter or paste text to summarize.';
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

    setState(() {
      _validationError = null;
      _isProcessing = true;
    });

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
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'txt'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final platformFile = result.files.first;
        final uploadInfo = UploadFileInfo.fromSelection(
          name: platformFile.name,
          sizeBytes: platformFile.size,
          path: platformFile.path,
          bytes: platformFile.bytes,
        );

        ref.read(uploadNotifierProvider.notifier).selectFile(uploadInfo);
        final uploadedDoc =
            await ref.read(uploadNotifierProvider.notifier).startUpload();

        if (mounted && uploadedDoc != null) {
          ref.read(uploadNotifierProvider.notifier).clearSelection();
          context.pushNamed(
            RouteNames.documentProcessing,
            pathParameters: {'id': uploadedDoc.id},
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('File selection error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedLength = ref.watch(selectedSummaryLengthProvider);
    final extractConcepts = ref.watch(extractKeyConceptsProvider);
    final extractFormulas = ref.watch(extractFormulasProvider);
    final extractExamPoints = ref.watch(extractExamPointsProvider);

    final text = _textController.text;
    final charCount = text.length;
    final words = text.trim().isEmpty
        ? 0
        : text.trim().split(RegExp(r'\s+')).length;

    return AppScaffold(
      appBar: AppBar(
        title: const Text('Summarize AI'),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Mode Toggle (Paste Text vs Upload Document)
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceSubtle,
                    borderRadius: AppSpacing.roundedMd,
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildModeTab(
                          title: 'Paste Text / Notes',
                          icon: Icons.edit_note_rounded,
                          isSelected: _selectedModeIndex == 0,
                          onTap: () => setState(() => _selectedModeIndex = 0),
                        ),
                      ),
                      Expanded(
                        child: _buildModeTab(
                          title: 'Upload Document',
                          icon: Icons.upload_file_rounded,
                          isSelected: _selectedModeIndex == 1,
                          onTap: () => setState(() => _selectedModeIndex = 1),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                if (_selectedModeIndex == 0) ...[
                  // Paste Text Area
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppSpacing.roundedLg,
                      border: Border.all(
                        color: _validationError != null
                            ? AppColors.error
                            : (_focusNode.hasFocus
                                ? AppColors.primary
                                : AppColors.border),
                        width: _focusNode.hasFocus ? 1.5 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF17213C).withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _textController,
                          focusNode: _focusNode,
                          minLines: 5,
                          maxLines: 8,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textPrimary,
                            height: 1.5,
                          ),
                          decoration: const InputDecoration(
                            hintText:
                                'Paste your lecture notes, textbook excerpt, study guide, or article here...',
                            hintStyle: TextStyle(
                              color: AppColors.textTertiary,
                              fontSize: 14,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        const Divider(height: 1),
                        const SizedBox(height: AppSpacing.xs),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '$charCount chars • ~$words words',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.textTertiary,
                                fontSize: 11,
                              ),
                            ),
                            if (text.isNotEmpty)
                              InkWell(
                                onTap: () => _textController.clear(),
                                child: Text(
                                  'Clear',
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  if (_validationError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _validationError!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],

                  const SizedBox(height: AppSpacing.lg),

                  // Pre-summarization Options: Length Selection
                  Text(
                    'Summary Length',
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      _buildLengthChip(
                        label: 'Short (TL;DR)',
                        value: SummaryLength.short,
                        isSelected: selectedLength == SummaryLength.short,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _buildLengthChip(
                        label: 'Medium',
                        value: SummaryLength.medium,
                        isSelected: selectedLength == SummaryLength.medium,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      _buildLengthChip(
                        label: 'In-Depth',
                        value: SummaryLength.long,
                        isSelected: selectedLength == SummaryLength.long,
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.md),

                  // Focus Extraction Chips
                  Text(
                    'Focus & Concepts Extraction',
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('🔍 Key Definitions'),
                        selected: extractConcepts,
                        onSelected: (val) => ref
                            .read(extractKeyConceptsProvider.notifier)
                            .state = val,
                        selectedColor: AppColors.primaryLight,
                      ),
                      FilterChip(
                        label: const Text('📐 Formulas & Math'),
                        selected: extractFormulas,
                        onSelected: (val) => ref
                            .read(extractFormulasProvider.notifier)
                            .state = val,
                        selectedColor: AppColors.primaryLight,
                      ),
                      FilterChip(
                        label: const Text('🎯 Exam High-Yield Points'),
                        selected: extractExamPoints,
                        onSelected: (val) => ref
                            .read(extractExamPointsProvider.notifier)
                            .state = val,
                        selectedColor: AppColors.primaryLight,
                      ),
                    ],
                  ),

                  const SizedBox(height: AppSpacing.lg),

                  // Action Button
                  AppButton(
                    label: 'Generate Summary',
                    icon: Icons.auto_awesome_rounded,
                    isLoading: _isProcessing,
                    onPressed: _handleSummarizeText,
                  ),
                ] else ...[
                  // Upload Document View
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: AppSpacing.roundedLg,
                      border: Border.all(
                        color: AppColors.border,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.cloud_upload_outlined,
                            size: 32,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Upload Lecture or Book File',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Supported formats: PDF, DOCX, TXT (up to 50MB)',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        ElevatedButton.icon(
                          onPressed: _handlePickAndUploadFile,
                          icon: const Icon(Icons.folder_open_rounded, size: 18),
                          label: const Text('Browse Files'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.xxl),

                // Relocated Recent Summaries Section
                const RecentSummariesSection(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeTab({
    required String title,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.roundedSm,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: AppSpacing.roundedSm,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF17213C).withValues(alpha: 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLengthChip({
    required String label,
    required SummaryLength value,
    required bool isSelected,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () {
          ref.read(selectedSummaryLengthProvider.notifier).state = value;
        },
        borderRadius: AppSpacing.roundedSm,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surface,
            borderRadius: AppSpacing.roundedSm,
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? Colors.white : AppColors.textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}
