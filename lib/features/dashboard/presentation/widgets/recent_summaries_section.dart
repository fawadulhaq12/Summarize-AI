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

class RecentSummariesSection extends ConsumerWidget {
  final int maxItems;

  const RecentSummariesSection({super.key, this.maxItems = 1});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentAsync = ref.watch(recentSummariesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.history_rounded,
                  size: 17,
                  color: AppColors.of(context).primaryDarkAccent,
                ),
                const SizedBox(width: 5),
                Text(
                  'Recent Summaries',
                  style: AppTypography.of(context).titleMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.of(context).textPrimary,
                    fontSize: 15,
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
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'AI Synthesized',
                    style: AppTypography.of(context).labelSmall!.copyWith(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: AppColors.of(context).primaryDarkAccent,
                    ),
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: () => context.pushNamed(RouteNames.summaryHistory),
              borderRadius: AppSpacing.roundedSm,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View All',
                      style: AppTypography.of(context).labelMedium!.copyWith(
                        color: AppColors.of(context).primaryDarkAccent,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 15,
                      color: AppColors.of(context).primaryDarkAccent,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        recentAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (err, _) => Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.of(context).surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.of(context).border),
            ),
            child: Text('Unable to load summaries: $err'),
          ),
          data: (summaries) {
            if (summaries.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  color: AppColors.of(context).surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.of(context).border),
                ),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 36,
                        color: AppColors.of(context).textTertiary,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'No summaries generated yet',
                        style: AppTypography.of(context).titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.of(context).textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Paste notes in the summarizer above or upload a document to get started.',
                        textAlign: TextAlign.center,
                        style: AppTypography.of(context).bodySmall!.copyWith(
                          color: AppColors.of(context).textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final displayItems = summaries.take(maxItems).toList();

            return Column(
              children: displayItems.map((summary) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: RecentSummaryCard(summary: summary),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class RecentSummaryCard extends ConsumerWidget {
  final SummaryModel summary;

  const RecentSummaryCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isPasted = summary.sourceType == SummarySourceType.pastedText;
    final timeStr = _formatTimestamp(summary.createdAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          // Set active summary in notifier and navigate
          ref
              .read(summaryGenerationNotifierProvider.notifier)
              .setSummary(summary);
          context.pushNamed(
            RouteNames.generatedSummary,
            pathParameters: {'id': summary.id},
          );
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.of(context).border, width: 1),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF17213C).withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Bar: Badge, Format, Timestamp
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: isPasted
                          ? AppColors.of(
                              context,
                            ).tintedSurface(const Color(0xFFEDE9FE))
                          : AppColors.of(context).primaryLight,
                      borderRadius: AppSpacing.roundedFull,
                      border: Border.all(
                        color: isPasted
                            ? const Color(0xFF8B5CF6).withValues(alpha: 0.25)
                            : AppColors.primary.withValues(alpha: 0.25),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isPasted
                              ? Icons.notes_rounded
                              : Icons.description_rounded,
                          size: 11,
                          color: isPasted
                              ? AppColors.of(
                                  context,
                                ).foreground(const Color(0xFF6D28D9))
                              : AppColors.of(context).primaryDarkAccent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isPasted ? 'PASTED' : 'DOC',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            color: isPasted
                                ? AppColors.of(
                                    context,
                                  ).foreground(const Color(0xFF6D28D9))
                                : AppColors.of(context).primaryDarkAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      summary.focusTagLabel,
                      style: AppTypography.of(context).labelSmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    timeStr,
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).textTertiary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Title
              Text(
                summary.documentTitle,
                style: AppTypography.of(context).titleSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(context).textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),

              // Content Snippet
              Text(
                summary.content,
                style: AppTypography.of(context).bodySmall!.copyWith(
                  color: AppColors.of(context).textSecondary,
                  height: 1.45,
                  fontSize: 12.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.sm),

              // Footer: Action Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.format_list_bulleted_rounded,
                          size: 14,
                          color: AppColors.of(context).textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${summary.keyPoints.length} key points',
                            style: AppTypography.of(context).labelSmall!
                                .copyWith(
                                  color: AppColors.of(context).textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Read Summary',
                        style: AppTypography.of(context).labelSmall!.copyWith(
                          color: AppColors.of(context).primaryDarkAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 13,
                        color: AppColors.of(context).primaryDarkAccent,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ago';
    } else {
      return '${diff.inDays}d ago';
    }
  }
}
