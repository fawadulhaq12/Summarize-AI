import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';

class SummaryActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final VoidCallback onTap;
  final String? badge;

  const SummaryActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark
        ? AppColors.darkSurface
        : AppColors.of(context).surface;
    final borderColor = isDark
        ? AppColors.darkBorder
        : AppColors.of(context).border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.of(context).textSecondary;
    final badgeFg = isDark ? AppColors.darkPrimaryDark : AppColors.primaryDark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final chevronBg = isDark
        ? AppColors.darkSurfaceSubtle
        : AppColors.of(context).background;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
            boxShadow: isDark ? null : AppSpacing.subtleShadow,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          title,
                          textAlign: TextAlign.start,
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: textPrimary,
                          ),
                        ),
                        if (badge != null) ...[
                          Text(
                            '·',
                            style: AppTypography.of(context).labelSmall!
                                .copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: textSecondary,
                                ),
                          ),
                          Text(
                            badge!,
                            style: AppTypography.of(context).labelSmall!
                                .copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: badgeFg,
                                ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      textAlign: TextAlign.start,
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: textSecondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: chevronBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 13,
                  color: primaryAccent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
