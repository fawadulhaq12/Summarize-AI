import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';

/// Refined Quick Action Feature Card matching the reference's shape language:
/// - Rounded rectangle (18–20dp)
/// - Soft cream/white surface with subtle border
/// - Centered icon in a pale sage container
/// - Clean, concise label below icon
/// - Whole card is tappable with smooth pressed feedback
class PrimaryFeatureCard extends StatelessWidget {
  final String title;
  final String? description;
  final IconData icon;
  final Color? accentColor;
  final VoidCallback onTap;
  final String? badge;

  const PrimaryFeatureCard({
    super.key,
    required this.title,
    this.description,
    required this.icon,
    this.accentColor,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveAccent = accentColor ?? AppColors.primaryDark;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppSpacing.roundedLg,
        border: Border.all(
          color: AppColors.border,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E2D12).withValues(alpha: 0.035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppSpacing.roundedLg,
          splashColor: AppColors.primaryLight.withValues(alpha: 0.7),
          highlightColor: AppColors.primaryLight.withValues(alpha: 0.35),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 15,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Centered Icon in pale sage container with crisp border
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: AppSpacing.roundedMd,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      width: 1.0,
                    ),
                  ),
                  child: Icon(
                    icon,
                    color: effectiveAccent,
                    size: 25,
                  ),
                ),
                const SizedBox(height: 9),

                // Concise High-Contrast Label
                Text(
                  title,
                  style: AppTypography.labelMedium.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    height: 1.25,
                    letterSpacing: -0.2,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
