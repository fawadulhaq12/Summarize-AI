import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';

/// Large Hero Card for Summarize AI
/// Refined with high text contrast, crisp typography, and an app-related
/// AI learning illustration.
class LearningHeroCard extends StatelessWidget {
  final VoidCallback? onCtaPressed;

  const LearningHeroCard({super.key, this.onCtaPressed});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final accent = AppColors.strongAccent(colors);
    final buttonColor = isDark ? colors.primary : accent;
    return Container(
      decoration: BoxDecoration(
        gradient: isDark ? AppColors.darkHeroGradient : AppColors.heroGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.outlineVariant, width: 1.0),
        boxShadow: AppSpacing.cardShadow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            // Ambient soft glowing background orbs cleanly positioned and soft
            Positioned(
              right: -15,
              bottom: -15,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primaryContainer.withValues(alpha: 0.28),
                ),
              ),
            ),
            Positioned(
              right: 45,
              top: -18,
              child: Container(
                width: 85,
                height: 85,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      (isDark ? colors.primary : AppColors.of(context).surface)
                          .withValues(alpha: isDark ? 0.08 : 0.40),
                ),
              ),
            ),

            // Main Content Area
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 360;
                  final showGraphic = constraints.maxWidth >= 270;

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Left Content Column
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Small category badge with high contrast
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4.5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surface.withValues(alpha: 0.95),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colors.primary.withValues(alpha: 0.35),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 11,
                                    color: AppColors.strongAccent(colors),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'SMART LEARNING',
                                      style: AppTypography.of(context)
                                          .labelSmall!
                                          .copyWith(
                                            color: AppColors.strongAccent(
                                              colors,
                                            ),
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.6,
                                            fontSize: 10,
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 9),

                            // Large Headline with high contrast and readable line wrapping
                            Text(
                              'Learn Smarter.\nAchieve More.',
                              style: AppTypography.of(context).headlineMedium!
                                  .copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: colors.onSurface,
                                    fontSize: isCompact ? 19 : 22,
                                    height: 1.22,
                                    letterSpacing: -0.4,
                                  ),
                            ),
                            const SizedBox(height: 6),

                            // Supporting description with rich readable contrast
                            Text(
                              'Summarize, plan and stay focused — all in one place.',
                              style: AppTypography.of(context).bodySmall!
                                  .copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.35,
                                  ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 14),

                            // Pill CTA Button with strong contrast
                            ElevatedButton(
                              onPressed:
                                  onCtaPressed ??
                                  () => context.pushNamed(RouteNames.summarize),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: buttonColor,
                                foregroundColor: colors.onPrimary,
                                elevation: 0,
                                shadowColor: Colors.transparent,
                                minimumSize: const Size(120, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(22),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Explore',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: colors.onPrimary,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 15,
                                    color: colors.onPrimary,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (showGraphic) ...[
                        const SizedBox(width: AppSpacing.sm),
                        // Right Side: App-Related AI Learning Illustration
                        _buildHeroIllustration(
                          isCompact: isCompact,
                          colors: colors,
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the app-related image / illustration inside the hero card
  Widget _buildHeroIllustration({
    required bool isCompact,
    required ColorScheme colors,
  }) {
    final isDark = colors.brightness == Brightness.dark;
    final size = isCompact ? 88.0 : 120.0;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Ambient soft glowing halo behind the illustration
          Container(
            width: size * 0.94,
            height: size * 0.94,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  (isDark ? colors.primary : Colors.white).withValues(
                    alpha: isDark ? 0.18 : 0.90,
                  ),
                  colors.primaryContainer.withValues(alpha: 0.45),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.65, 1.0],
              ),
            ),
          ),

          // App-related 3D AI open book & smart learning illustration
          Image.asset(
            'assets/images/learning_hero.png',
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            errorBuilder: (context, error, stackTrace) => Image.asset(
              'assets/images/learning_hero.jpg',
              width: size,
              height: size,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) =>
                  _buildFallbackVectorIllustration(
                    size: size,
                    isCompact: isCompact,
                    colors: colors,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  /// Fallback vector graphic if image asset is unavailable
  Widget _buildFallbackVectorIllustration({
    required double size,
    required bool isCompact,
    required ColorScheme colors,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.92),
        shape: BoxShape.circle,
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.strongAccent(colors).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.68,
            height: size * 0.68,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.35),
                width: 1,
              ),
            ),
            child: Icon(
              Icons.auto_stories_rounded,
              size: isCompact ? 30 : 40,
              color: AppColors.strongAccent(colors),
            ),
          ),
          Positioned(
            top: size * 0.12,
            right: size * 0.12,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: isCompact ? 14 : 18,
              color: colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
