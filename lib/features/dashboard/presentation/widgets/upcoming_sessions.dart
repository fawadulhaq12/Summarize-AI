import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/entities/dashboard_entities.dart';

class UpcomingSessions extends StatelessWidget {
  final List<UpcomingSessionItem> sessions;

  const UpcomingSessions({super.key, required this.sessions});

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
                'Upcoming Study Sessions',
                style: AppTypography.of(context).titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(context).textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () => context.goNamed(RouteNames.study),
              child: Text(
                'View All',
                style: AppTypography.of(context).titleSmall!.copyWith(
                  color: AppColors.of(context).primaryAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: sessions.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final session = sessions[index];
            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: AppColors.of(context).surface,
                borderRadius: AppSpacing.roundedMd,
                border: Border.all(color: AppColors.of(context).border),
                boxShadow: AppSpacing.subtleShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.of(context).primaryLight,
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: Icon(
                      Icons.alarm_rounded,
                      color: AppColors.of(context).primaryAccent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.title,
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.of(context).textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.category,
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.of(
                        context,
                      ).tintedSurface(const Color(0xFFF1F5F9)),
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: Text(
                      session.time,
                      style: AppTypography.of(context).labelSmall!.copyWith(
                        color: AppColors.of(context).textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
