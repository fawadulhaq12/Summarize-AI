import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/document_model.dart';
import '../../domain/models/processing_step.dart';
import '../providers/documents_provider.dart';

class DocumentProcessingScreen extends ConsumerWidget {
  final String documentId;

  const DocumentProcessingScreen({super.key, required this.documentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docAsync = ref.watch(documentDetailsProvider(documentId));
    final processingState = ref.watch(
      documentProcessingNotifierProvider(documentId),
    );

    return AppScaffold(
      appBar: const AppTransparentAppBar(
        title: 'Document Processing',
        fallbackRouteName: RouteNames.documents,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: docAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) =>
                  Center(child: Text('Error loading document: $err')),
              data: (doc) {
                final document =
                    doc ??
                    DocumentModel(
                      id: documentId,
                      title: 'Processing Document',
                      type: DocumentType.pdf,
                      sizeBytes: 1024 * 1024,
                      createdAt: DateTime.now(),
                    );

                final isReady = processingState.status == DocumentStatus.ready;
                final isFailed =
                    processingState.status == DocumentStatus.failed;
                final isCancelled =
                    processingState.status == DocumentStatus.cancelled;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Document Summary Header
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: document.type.backgroundColor,
                              borderRadius: AppSpacing.roundedSm,
                            ),
                            child: Icon(
                              document.type.icon,
                              color: document.type.color,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  document.title,
                                  style: AppTypography.of(context).titleMedium!
                                      .copyWith(fontWeight: FontWeight.w700),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${document.type.label} • ${document.formattedSize}',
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: processingState.status.color.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: AppSpacing.roundedFull,
                              border: Border.all(
                                color: processingState.status.color.withValues(
                                  alpha: 0.3,
                                ),
                              ),
                            ),
                            child: Text(
                              processingState.status.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: processingState.status.color,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Overall Progress Indicator
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      decoration: BoxDecoration(
                        color: AppColors.of(context).surface,
                        borderRadius: AppSpacing.roundedMd,
                        border: Border.all(color: AppColors.of(context).border),
                        boxShadow: AppSpacing.cardShadow,
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                isReady
                                    ? 'Processing Complete!'
                                    : (isFailed
                                          ? 'Processing Failed'
                                          : (isCancelled
                                                ? 'Processing Cancelled'
                                                : 'Processing Pipeline...')),
                                style: AppTypography.of(context).titleMedium!
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isReady
                                          ? AppColors.of(context).success
                                          : (isFailed
                                                ? AppColors.of(context).error
                                                : AppColors.of(
                                                    context,
                                                  ).textPrimary),
                                    ),
                              ),
                              Text(
                                '${(processingState.progress * 100).toInt()}%',
                                style: AppTypography.of(context).titleMedium!
                                    .copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.of(
                                        context,
                                      ).primaryAccent,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: processingState.progress,
                              minHeight: 10,
                              backgroundColor: AppColors.of(context).border,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isReady
                                    ? AppColors.of(context).success
                                    : (isFailed
                                          ? AppColors.of(context).error
                                          : AppColors.primary),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Document extraction and preparation',
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: AppColors.of(context).textTertiary,
                                ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Explicit Stepper Stages
                    Text(
                      'Pipeline Stages',
                      style: AppTypography.of(
                        context,
                      ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    ...ProcessingStep.standardSteps.map((step) {
                      final isCurrent = processingState.status == step.status;
                      final isDone = _isStepDone(
                        processingState.status,
                        step.status,
                      );

                      return _ProcessingStepTile(
                        step: step,
                        isCurrent: isCurrent,
                        isDone: isDone,
                        isFailed: isFailed && isCurrent,
                      );
                    }),

                    const SizedBox(height: AppSpacing.xl),

                    // Failure message card if any
                    if (isFailed) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.of(
                            context,
                          ).error.withValues(alpha: 0.1),
                          borderRadius: AppSpacing.roundedMd,
                          border: Border.all(
                            color: AppColors.of(
                              context,
                            ).error.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.of(context).error,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Text(
                                processingState.errorMessage ??
                                    'An unexpected error occurred during extraction. Please retry.',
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

                    // Action Buttons depending on state
                    if (isReady) ...[
                      AppButton(
                        label: 'Summarize Now',
                        icon: Icons.auto_awesome_rounded,
                        onPressed: () {
                          context.pushReplacementNamed(
                            RouteNames.summarize,
                            extra: {'documentId': documentId},
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      AppButton(
                        label: 'View Document Details',
                        variant: AppButtonVariant.outline,
                        icon: Icons.description_outlined,
                        onPressed: () {
                          context.pushReplacementNamed(
                            RouteNames.documentDetails,
                            pathParameters: {'id': documentId},
                          );
                        },
                      ),
                    ] else if (isFailed || isCancelled) ...[
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: 'Back to Library',
                              variant: AppButtonVariant.outline,
                              onPressed: () =>
                                  context.goNamed(RouteNames.documents),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: AppButton(
                              label: 'Retry Processing',
                              icon: Icons.refresh_rounded,
                              onPressed: () {
                                ref
                                    .read(
                                      documentProcessingNotifierProvider(
                                        documentId,
                                      ).notifier,
                                    )
                                    .retry();
                              },
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      AppButton(
                        label: 'Cancel Processing',
                        variant: AppButtonVariant.outline,
                        icon: Icons.cancel_outlined,
                        onPressed: () {
                          ref
                              .read(
                                documentProcessingNotifierProvider(
                                  documentId,
                                ).notifier,
                              )
                              .cancel();
                        },
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  bool _isStepDone(DocumentStatus current, DocumentStatus step) {
    if (current == DocumentStatus.ready) return true;
    final order = [
      DocumentStatus.uploading,
      DocumentStatus.extracting,
      DocumentStatus.indexing,
      DocumentStatus.ready,
    ];
    final currentIndex = order.indexOf(current);
    final stepIndex = order.indexOf(step);
    return currentIndex > stepIndex;
  }
}

class _ProcessingStepTile extends StatelessWidget {
  final ProcessingStep step;
  final bool isCurrent;
  final bool isDone;
  final bool isFailed;

  const _ProcessingStepTile({
    required this.step,
    required this.isCurrent,
    required this.isDone,
    required this.isFailed,
  });

  @override
  Widget build(BuildContext context) {
    Color iconColor;
    Color bgColor;
    Widget statusWidget;

    if (isDone) {
      iconColor = AppColors.of(context).success;
      bgColor = AppColors.of(context).success.withValues(alpha: 0.12);
      statusWidget = Icon(
        Icons.check_circle_rounded,
        color: AppColors.of(context).success,
        size: 22,
      );
    } else if (isFailed) {
      iconColor = AppColors.of(context).error;
      bgColor = AppColors.of(context).error.withValues(alpha: 0.12);
      statusWidget = Icon(
        Icons.cancel_rounded,
        color: AppColors.of(context).error,
        size: 22,
      );
    } else if (isCurrent) {
      iconColor = AppColors.primary;
      bgColor = AppColors.of(context).primaryLight;
      statusWidget = const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      );
    } else {
      iconColor = AppColors.of(context).textTertiary;
      bgColor = AppColors.of(context).background;
      statusWidget = Icon(
        Icons.circle_outlined,
        color: AppColors.of(context).textTertiary,
        size: 20,
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isCurrent
            ? AppColors.of(context).primaryLight.withValues(alpha: 0.35)
            : AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(
          color: isCurrent
              ? AppColors.primary.withValues(alpha: 0.4)
              : AppColors.of(context).border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(step.icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: AppTypography.of(context).titleSmall!.copyWith(
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                    color: isCurrent
                        ? AppColors.of(context).primaryDarkAccent
                        : AppColors.of(context).textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  step.description,
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    color: AppColors.of(context).textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          statusWidget,
        ],
      ),
    );
  }
}
