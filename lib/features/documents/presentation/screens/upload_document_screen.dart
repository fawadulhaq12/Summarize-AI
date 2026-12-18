import '../../../../core/services/document_picker_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../providers/documents_provider.dart';

class UploadDocumentScreen extends ConsumerStatefulWidget {
  const UploadDocumentScreen({super.key});

  @override
  ConsumerState<UploadDocumentScreen> createState() =>
      _UploadDocumentScreenState();
}

class _UploadDocumentScreenState extends ConsumerState<UploadDocumentScreen> {
  bool _isPicking = false;

  Future<void> _pickFile() async {
    setState(() => _isPicking = true);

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
          context.showSnackBar(pickerResult.userErrorMessage!, isError: true);
        }
        return;
      }

      if (pickerResult.file != null) {
        ref
            .read(uploadNotifierProvider.notifier)
            .selectFile(pickerResult.file!);
      }
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  Future<void> _handleUpload() async {
    final uploadNotifier = ref.read(uploadNotifierProvider.notifier);
    final uploadedDoc = await uploadNotifier.startUpload();

    if (mounted && uploadedDoc != null) {
      // Clear selection and navigate to processing screen
      uploadNotifier.clearSelection();
      context.pushReplacementNamed(
        RouteNames.documentProcessing,
        pathParameters: {'id': uploadedDoc.id},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final uploadState = ref.watch(uploadNotifierProvider);
    final selectedFile = uploadState.selectedFile;

    return AppScaffold(
      appBar: const AppTransparentAppBar(
        title: 'Upload Document',
        fallbackRouteName: RouteNames.documents,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Demo Mode Info Banner
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.of(
                      context,
                    ).primaryLight.withValues(alpha: 0.6),
                    borderRadius: AppSpacing.roundedMd,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.of(context).primaryAccent,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Your document is uploaded securely and prepared for study.',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).primaryDarkAccent,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),

                // Drag/Tap File Picker Area
                InkWell(
                  onTap: uploadState.isUploading || _isPicking
                      ? null
                      : _pickFile,
                  borderRadius: AppSpacing.roundedLg,
                  child: Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: AppColors.of(context).surface,
                      borderRadius: AppSpacing.roundedLg,
                      border: Border.all(
                        color: uploadState.error != null
                            ? AppColors.of(context).error
                            : (selectedFile != null
                                  ? AppColors.primary
                                  : AppColors.of(context).border),
                        width: 2,
                        strokeAlign: BorderSide.strokeAlignInside,
                      ),
                      boxShadow: AppSpacing.cardShadow,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: selectedFile != null
                                ? AppColors.of(context).primaryLight
                                : AppColors.of(context).background,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _isPicking
                                ? Icons.hourglass_top_rounded
                                : (selectedFile != null
                                      ? Icons.check_circle_rounded
                                      : Icons.cloud_upload_outlined),
                            size: 32,
                            color: selectedFile != null
                                ? AppColors.of(context).primaryAccent
                                : AppColors.of(context).textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          _isPicking
                              ? 'Opening file browser...'
                              : (selectedFile != null
                                    ? 'File Selected: ${selectedFile.name}'
                                    : 'Tap to Browse or Drop File'),
                          style: AppTypography.of(context).titleMedium!
                              .copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.of(context).textPrimary,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Supported formats: PDF, DOCX, TXT • Maximum size: 50 MB',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // Error Banner if invalid
                if (uploadState.error != null) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.of(context).error.withValues(alpha: 0.1),
                      borderRadius: AppSpacing.roundedMd,
                      border: Border.all(
                        color: AppColors.of(
                          context,
                        ).error.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.of(context).error,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            uploadState.error!,
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: AppColors.of(context).error,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Selected File Card
                if (selectedFile != null) ...[
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: selectedFile.isValid
                                ? AppColors.of(context).primaryLight
                                : AppColors.of(
                                    context,
                                  ).error.withValues(alpha: 0.1),
                            borderRadius: AppSpacing.roundedSm,
                          ),
                          child: Icon(
                            selectedFile.isValid
                                ? Icons.insert_drive_file_rounded
                                : Icons.warning_rounded,
                            color: selectedFile.isValid
                                ? AppColors.of(context).primaryAccent
                                : AppColors.of(context).error,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                selectedFile.name,
                                style: AppTypography.of(context).titleSmall!
                                    .copyWith(fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${selectedFile.extension.toUpperCase()} • ${selectedFile.formattedSize}',
                                style: AppTypography.of(context).bodySmall!
                                    .copyWith(
                                      color: AppColors.of(
                                        context,
                                      ).textSecondary,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        if (!uploadState.isUploading)
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              color: AppColors.of(context).textTertiary,
                            ),
                            onPressed: () {
                              ref
                                  .read(uploadNotifierProvider.notifier)
                                  .clearSelection();
                            },
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Upload Progress Bar
                if (uploadState.isUploading) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.of(context).surface,
                      borderRadius: AppSpacing.roundedMd,
                      border: Border.all(color: AppColors.of(context).border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Uploading to local storage...',
                              style: AppTypography.of(context).titleSmall!
                                  .copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '${(uploadState.progress * 100).toInt()}%',
                              style: AppTypography.of(context).titleSmall!
                                  .copyWith(
                                    color: AppColors.of(context).primaryAccent,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: uploadState.progress,
                            minHeight: 8,
                            backgroundColor: AppColors.of(context).border,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Cancel',
                        variant: AppButtonVariant.outline,
                        onPressed: uploadState.isUploading
                            ? () => ref
                                  .read(uploadNotifierProvider.notifier)
                                  .cancelUpload()
                            : () => Navigator.of(context).pop(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: uploadState.isUploading
                            ? 'Uploading...'
                            : 'Upload & Process',
                        icon: Icons.rocket_launch_rounded,
                        isLoading: uploadState.isUploading,
                        onPressed:
                            selectedFile != null &&
                                selectedFile.isValid &&
                                !uploadState.isUploading
                            ? _handleUpload
                            : null,
                      ),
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
}
