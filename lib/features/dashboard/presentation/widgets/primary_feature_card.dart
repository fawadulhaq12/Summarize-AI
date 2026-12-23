import '../../../../core/widgets/learning_category_icon.dart';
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
  final IconData? icon;
  final LearningCategory? category;
  final Color? accentColor;
  final VoidCallback onTap;
  final String? badge;

  const PrimaryFeatureCard({
    super.key,
    required this.title,
    this.description,
    this.icon,
    this.category,
    this.accentColor,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final effectiveAccent = accentColor ?? AppColors.strongAccent(colors);

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant, width: 1.0),
        boxShadow: AppSpacing.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: colors.primaryContainer.withValues(alpha: 0.7),
          highlightColor: colors.primaryContainer.withValues(alpha: 0.35),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Centered Icon in pale sage container with crisp border
                if (category case final value?)
                  LearningCategoryIcon(value, size: 48)
                else
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.3),
                        width: 1.0,
                      ),
                    ),
                    child: Icon(icon, color: effectiveAccent, size: 24),
                  ),
                const SizedBox(height: 9),

                // Keep action names readable at larger text scales.
                Text(
                  title,
                  style: AppTypography.of(context).labelMedium!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                    fontSize: 12,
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
