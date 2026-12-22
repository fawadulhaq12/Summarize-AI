import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';

class LearningHeroCard extends StatelessWidget {
  const LearningHeroCard({super.key, this.onCtaPressed});

  final VoidCallback? onCtaPressed;

  static const _heading = 'Learn Smarter\nAchieve More.';
  static const _description = 'Your smart study assistant\nfor every subject.';
  static const _imagePath = 'assets/images/learning_hero.png';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = colors.brightness == Brightness.dark;
    final typography = AppTypography.of(context);
    final accent = AppColors.strongAccent(colors);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        gradient: isDark ? AppColors.darkHeroGradient : AppColors.heroGradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.outlineVariant),
        boxShadow: AppSpacing.cardShadow,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final headingStyle = typography.headlineMedium!.copyWith(
            color: colors.onSurface,
            fontWeight: FontWeight.w800,
            fontSize: constraints.maxWidth < 270 ? 19 : 22,
            height: 1.18,
            letterSpacing: -0.4,
          );
          final descriptionStyle = typography.bodySmall!.copyWith(
            color: colors.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w400,
            height: 1.4,
          );

          final textWidth = math.max(
            _textWidth(context, _heading, headingStyle),
            _textWidth(context, _description, descriptionStyle),
          );
          final availableArtworkWidth =
              constraints.maxWidth - textWidth - AppSpacing.sm;
          final artworkSize = math.min(120.0, availableArtworkWidth);
          final content = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.menu_book_outlined, size: 16, color: accent),
                  const SizedBox(width: AppSpacing.xxs),
                  Flexible(
                    child: Text(
                      'Smart Learning',
                      style: typography.labelMedium!.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(_heading, style: headingStyle),
              const SizedBox(height: AppSpacing.xs),
              Text(_description, style: descriptionStyle),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed:
                    onCtaPressed ??
                    () => context.pushNamed(RouteNames.summarize),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: AppColors.textLight,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  minimumSize: const Size(120, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  side: isDark ? BorderSide(color: colors.primary) : null,
                  shape: const StadiumBorder(),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'Explore',
                        style: typography.labelLarge!.copyWith(
                          color: AppColors.textLight,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Icon(Icons.arrow_forward_rounded, size: 16),
                  ],
                ),
              ),
            ],
          );

          if (artworkSize < 64) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                content,
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _illustration(
                    math.min(88, constraints.maxWidth),
                    accent,
                  ),
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: content),
              const SizedBox(width: AppSpacing.sm),
              _illustration(artworkSize, accent),
            ],
          );
        },
      ),
    );
  }

  double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  Widget _illustration(double size, Color accent) {
    return Image.asset(
      _imagePath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => Image.asset(
        'assets/images/learning_hero.jpg',
        width: size,
        height: size,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => SizedBox.square(
          dimension: size,
          child: Icon(
            Icons.menu_book_outlined,
            size: size * 0.5,
            color: accent,
          ),
        ),
      ),
    );
  }
}
