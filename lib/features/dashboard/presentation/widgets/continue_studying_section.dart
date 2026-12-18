import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';

class ContinueStudyingItem {
  final String subject;
  final String chapter;
  final String topic;
  final int progress;
  final String documentId;
  final Color color;

  const ContinueStudyingItem({
    required this.subject,
    required this.chapter,
    required this.topic,
    required this.progress,
    required this.documentId,
    required this.color,
  });
}

class ContinueStudyingSection extends StatelessWidget {
  final List<ContinueStudyingItem> items;

  const ContinueStudyingSection({
    super.key,
    this.items = const [
      ContinueStudyingItem(
        subject: 'Pharmacology',
        chapter: 'Chapter 2: Pharmacokinetics',
        topic: 'Drug Absorption & First-Pass Metabolism',
        progress: 65,
        documentId: 'doc-1',
        color: Color(0xFF3B82F6),
      ),
      ContinueStudyingItem(
        subject: 'Machine Learning',
        chapter: 'Chapter 3: Deep Neural Networks',
        topic: 'Gradient Descent & Backpropagation',
        progress: 40,
        documentId: 'doc-2',
        color: Color(0xFF8B5CF6),
      ),
    ],
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Continue Studying',
                style: AppTypography.of(context).titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(context).textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () {
                context.goNamed(RouteNames.study);
              },
              child: const Text('View All'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...items.map((item) => _buildStudyCard(context, item)),
      ],
    );
  }

  Widget _buildStudyCard(BuildContext context, ContinueStudyingItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedLg,
        border: Border.all(color: AppColors.of(context).border),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.12),
                    borderRadius: AppSpacing.roundedSm,
                  ),
                  child: Text(
                    item.subject,
                    style: AppTypography.of(context).labelSmall!.copyWith(
                      color: item.color,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${item.progress}% Completed',
                style: AppTypography.of(context).labelSmall!.copyWith(
                  color: AppColors.of(context).textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            item.chapter,
            style: AppTypography.of(
              context,
            ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            item.topic,
            style: AppTypography.of(
              context,
            ).bodySmall!.copyWith(color: AppColors.of(context).textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: item.progress / 100.0,
              backgroundColor: AppColors.of(context).border,
              valueColor: AlwaysStoppedAnimation<Color>(item.color),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  context.pushNamed(
                    RouteNames.generatedSummary,
                    pathParameters: {'id': item.documentId},
                  );
                },
                icon: const Icon(Icons.menu_book_rounded, size: 14),
                label: const Text('Read Summary'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.of(context).textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 32),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  context.pushNamed(
                    RouteNames.mcqGenerator,
                    pathParameters: {'id': item.documentId},
                  );
                },
                icon: const Icon(Icons.play_circle_filled_rounded, size: 14),
                label: const Text('Continue Learning'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: item.color,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 32),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
