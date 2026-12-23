import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';

/// Lightweight secondary card on Home showing exactly ONE recent learning item.
class ContinueActivityCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final double progress;
  final String documentId;
  final VoidCallback? onTap;

  const ContinueActivityCard({
    super.key,
    this.title = 'No study plan yet',
    this.subtitle = 'Create a plan to start revising',
    this.progress = 0,
    this.documentId = '',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = AppColors.strongAccent(colors);
    final percentInt = (progress * 100).toInt();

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
                  fontWeight: FontWeight.w800,
                  color: colors.onSurface,
                  fontSize: 16,
                  letterSpacing: -0.2,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => context.goNamed(RouteNames.study),
              style: TextButton.styleFrom(
                minimumSize: const Size(60, 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                'View All',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.outlineVariant, width: 1.0),
            boxShadow: AppSpacing.cardShadow,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap:
                  onTap ??
                  () {
                    if (documentId.isEmpty) {
                      context.goNamed(RouteNames.study);
                      return;
                    }
                    context.pushNamed(
                      RouteNames.documentDetails,
                      pathParameters: {'id': documentId},
                    );
                  },
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    // Book/Subject Icon
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors.primary.withValues(alpha: 0.35),
                          width: 1.0,
                        ),
                      ),
                      child: Icon(
                        Icons.menu_book_rounded,
                        color: accent,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),

                    // Information & Progress bar with high contrast
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: AppTypography.of(context).titleSmall!
                                      .copyWith(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                        color: colors.onSurface,
                                        letterSpacing: -0.2,
                                      ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$percentInt%',
                                style: AppTypography.of(context).labelLarge!
                                    .copyWith(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitle,
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w400,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: progress,
                              semanticsLabel: 'Study progress',
                              minHeight: 6.0,
                              backgroundColor: colors.primaryContainer,
                              valueColor: AlwaysStoppedAnimation<Color>(accent),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),

                    // Refined circular arrow action for enhanced visibility
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: colors.surfaceContainerLow,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.outlineVariant,
                          width: 1.0,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 12,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
