import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.splashGradient),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isNarrow = constraints.maxWidth < 360;
              final hPadding = isNarrow ? AppSpacing.md : AppSpacing.lg;

              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: hPadding,
                        vertical: isNarrow ? AppSpacing.sm : AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: isNarrow ? AppSpacing.sm : AppSpacing.md,
                          ),

                          // Refined Brand Logo Badge
                          Container(
                            width: isNarrow ? 56 : 64,
                            height: isNarrow ? 56 : 64,
                            decoration: BoxDecoration(
                              color: AppColors.of(
                                context,
                              ).surface.withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.32),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.14),
                                  blurRadius: 16,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.psychology_rounded,
                              size: isNarrow ? 32 : 36,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),

                          // Product Name & Tagline
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'RecallAI',
                              style: AppTypography.of(context).displayLarge!
                                  .copyWith(
                                    color: Colors.white,
                                    fontSize: isNarrow ? 26 : 30,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              'Study Smarter,\nBe More Productive',
                              style: AppTypography.of(context).titleMedium!
                                  .copyWith(
                                    color: const Color(0xFFE4EFD7),
                                    fontSize: isNarrow ? 13.5 : 15,
                                    height: 1.35,
                                    fontWeight: FontWeight.w500,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                          SizedBox(
                            height: isNarrow ? AppSpacing.sm : AppSpacing.md,
                          ),

                          // Central Hero Graphic with Balanced Floating Feature Cards
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: _HeroGraphic(),
                              ),
                            ),
                          ),
                          SizedBox(
                            height: isNarrow ? AppSpacing.sm : AppSpacing.md,
                          ),

                          // Feature Badges Row
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: isNarrow ? 8 : 10,
                            runSpacing: 8,
                            children: const [
                              _FeatureBadge(
                                icon: Icons.summarize_rounded,
                                label: 'Summaries',
                              ),
                              _FeatureBadge(
                                icon: Icons.quiz_rounded,
                                label: 'MCQs',
                              ),
                              _FeatureBadge(
                                icon: Icons.check_circle_rounded,
                                label: 'Tasks',
                              ),
                            ],
                          ),
                          SizedBox(
                            height: isNarrow ? AppSpacing.md : AppSpacing.lg,
                          ),

                          // Get Started Button
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(
                                      0xFF16250B,
                                    ).withValues(alpha: 0.28),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: AppButton(
                                label: 'Get Started',
                                backgroundColor: AppColors.of(context).surface,
                                textColor: AppColors.of(
                                  context,
                                ).primaryDarkAccent,
                                height: isNarrow ? 50 : 54,
                                onPressed: () {
                                  context.goNamed(RouteNames.onboarding);
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HeroGraphic extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360, maxHeight: 290),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer subtle aura ring
          Container(
            width: 220,
            height: 220,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.of(context).surface.withValues(alpha: 0.06),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.10),
                width: 1,
              ),
            ),
          ),

          // Inner halo ring
          Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.of(context).surface.withValues(alpha: 0.09),
            ),
          ),

          // Central Study Character & Hub
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.of(context).surface.withValues(alpha: 0.95),
                  borderRadius: AppSpacing.roundedFull,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.school_rounded,
                      size: 14,
                      color: AppColors.of(context).primaryAccent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'AI Study Partner',
                      style: AppTypography.of(context).labelSmall!.copyWith(
                        color: AppColors.of(context).primaryDarkAccent,
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: AppColors.of(context).surface,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF16250B).withValues(alpha: 0.22),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.of(context).primaryLight,
                    ),
                    child: Icon(
                      Icons.person_rounded,
                      size: 42,
                      color: AppColors.of(context).primaryDarkAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Floating Card Top-Right: AI Summary
          Positioned(
            top: 6,
            right: 6,
            child: const _FloatingCard(
              icon: Icons.auto_awesome_rounded,
              iconColor: Color(0xFFB45309),
              iconBgColor: Color(0xFFFEF3C7),
              title: 'AI Summary',
              subtitle: '12 Key Points',
            ),
          ),

          // Floating Card Bottom-Left: Practice MCQs
          Positioned(
            bottom: 6,
            left: 6,
            child: _FloatingCard(
              icon: Icons.quiz_rounded,
              iconColor: AppColors.of(context).primaryDarkAccent,
              iconBgColor: AppColors.of(context).primaryLight,
              title: 'Practice MCQs',
              subtitle: 'Instant Feedback',
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String title;
  final String subtitle;

  const _FloatingCard({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.9),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF16250B).withValues(alpha: 0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: iconBgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: AppTypography.of(context).labelSmall!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(context).textPrimary,
                  fontSize: 11.5,
                ),
              ),
              Text(
                subtitle,
                style: AppTypography.of(context).labelSmall!.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: AppColors.of(context).textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeatureBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface.withValues(alpha: 0.15),
        borderRadius: AppSpacing.roundedFull,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
