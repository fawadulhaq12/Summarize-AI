import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../action_items/domain/models/action_item_model.dart';
import '../../../action_items/presentation/providers/action_items_provider.dart';
import '../../domain/entities/dashboard_entities.dart';
import 'recent_summaries_section.dart';

class WorkDashboardSection extends ConsumerWidget {
  final DashboardData data;

  const WorkDashboardSection({super.key, required this.data});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendingItemsAsync = ref.watch(pendingActionItemsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Recent Summaries Feed
        const RecentSummariesSection(),
        const SizedBox(height: AppSpacing.lg),

        // 2. Action Items Awaiting Approval / Conversion
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      'Extracted Action Items',
                      style: AppTypography.of(context).titleMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.of(context).textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.of(
                        context,
                      ).tintedSurface(const Color(0xFFFEF3C7)),
                      borderRadius: AppSpacing.roundedFull,
                    ),
                    child: const Text(
                      'Review Needed',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFD97706),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () {
                context.pushNamed(
                  RouteNames.actionItems,
                  pathParameters: {'id': 'doc-1'},
                );
              },
              child: const Text('Review All'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Synthesized from your recent documents and notes. Review before converting to tasks.',
          style: AppTypography.of(
            context,
          ).bodySmall!.copyWith(color: AppColors.of(context).textSecondary),
        ),
        const SizedBox(height: AppSpacing.sm),

        pendingItemsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (err, _) => Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.of(context).surface,
              borderRadius: AppSpacing.roundedMd,
              border: Border.all(color: AppColors.of(context).border),
            ),
            child: Text('Unable to load action items: $err'),
          ),
          data: (items) {
            if (items.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.of(context).surface,
                  borderRadius: AppSpacing.roundedMd,
                  border: Border.all(color: AppColors.of(context).border),
                ),
                child: Center(
                  child: Text(
                    'No pending action items. Generate a summary to extract action points.',
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).textSecondary,
                    ),
                  ),
                ),
              );
            }

            return Column(
              children: items.take(3).map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _ActionItemPreviewCard(item: item),
                );
              }).toList(),
            );
          },
        ),

        const SizedBox(height: AppSpacing.lg),

        // 3. Work & Productivity Shortcuts
        Text(
          'Productivity Shortcuts',
          style: AppTypography.of(context).titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.of(context).textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _WorkShortcutCard(
                title: 'Review Actions',
                subtitle: 'Approve & convert',
                icon: Icons.checklist_rounded,
                color: const Color(0xFFD97706),
                bgColor: const Color(0xFFFEF3C7),
                onTap: () {
                  context.pushNamed(
                    RouteNames.actionItems,
                    pathParameters: {'id': 'doc-1'},
                  );
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _WorkShortcutCard(
                title: 'Task Tracker',
                subtitle: 'Assigned deadlines',
                icon: Icons.task_alt_rounded,
                color: const Color(0xFF16A34A),
                bgColor: const Color(0xFFDCFCE7),
                onTap: () => context.goNamed(RouteNames.tasks),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _WorkShortcutCard(
                title: 'Check Similarity',
                subtitle: 'Verify integrity',
                icon: Icons.find_in_page_rounded,
                color: const Color(0xFF0284C7),
                bgColor: const Color(0xFFE0F2FE),
                onTap: () => context.pushNamed(RouteNames.plagiarism),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _WorkShortcutCard(
                title: 'Library Archive',
                subtitle: 'All documents',
                icon: Icons.folder_rounded,
                color: const Color(0xFF4355F5),
                bgColor: const Color(0xFFEEF2FF),
                onTap: () => context.goNamed(RouteNames.documents),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ActionItemPreviewCard extends StatelessWidget {
  final ActionItem item;

  const _ActionItemPreviewCard({required this.item});

  @override
  Widget build(BuildContext context) {
    Color priorityColor;
    switch (item.priority) {
      case ActionItemPriority.high:
        priorityColor = AppColors.of(context).error;
        break;
      case ActionItemPriority.medium:
        priorityColor = AppColors.of(context).warning;
        break;
      case ActionItemPriority.low:
        priorityColor = AppColors.of(context).success;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: AppColors.of(context).border),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: priorityColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: AppTypography.of(context).titleSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (item.description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.description!,
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).textSecondary,
                      fontSize: 11,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: priorityColor.withValues(alpha: 0.1),
                        borderRadius: AppSpacing.roundedFull,
                      ),
                      child: Text(
                        '${item.priority.label.toUpperCase()} PRIORITY',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: priorityColor,
                        ),
                      ),
                    ),
                    if (item.sourceReference != null) ...[
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          item.sourceReference!.section,
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).textTertiary,
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkShortcutCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  const _WorkShortcutCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.roundedMd,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: AppColors.of(context).border),
            boxShadow: AppSpacing.subtleShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: AppSpacing.roundedSm,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.of(context).titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
