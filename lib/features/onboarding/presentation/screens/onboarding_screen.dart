import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../providers/onboarding_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<_OnboardingItem> _pages = [
    _OnboardingItem(
      title: 'Summarize Documents',
      subtitle:
          'Get instant AI summaries, key takeaways, and conceptual highlights from PDFs, DOCX, and notes in seconds.',
      icon: Icons.auto_stories_rounded,
      accentColor: AppColors.primary,
      lightColor: AppColors.primaryLight,
    ),
    _OnboardingItem(
      title: 'Generate Practice Questions',
      subtitle:
          'Transform lengthy study material into active recall MCQs, flashcards, and conceptual quizzes.',
      icon: Icons.psychology_rounded,
      accentColor: AppColors.primaryDark,
      lightColor: Color(0xFFE5EFE0),
    ),
    _OnboardingItem(
      title: 'Check Document Similarity',
      subtitle:
          'Scan and compare research papers with online sources to verify uniqueness and academic integrity.',
      icon: Icons.find_in_page_rounded,
      accentColor: Color(0xFF446522),
      lightColor: Color(0xFFE1EDCE),
    ),
    _OnboardingItem(
      title: 'Manage Tasks & Study Sessions',
      subtitle:
          'Organize study goals, track your streak, and receive intelligent reminders for spaced repetition.',
      icon: Icons.task_alt_rounded,
      accentColor: AppColors.primary,
      lightColor: Color(0xFFDCE8CB),
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(onboardingCompletedProvider.notifier).completeOnboarding();
    if (mounted) {
      context.goNamed(RouteNames.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _pages.length - 1;

    return AppScaffold(
      body: LayoutBuilder(
        builder: (context, rootConstraints) {
          final isNarrow = rootConstraints.maxWidth < 360;
          final hPadding = isNarrow ? AppSpacing.sm : AppSpacing.lg;

          return Column(
            children: [
              // Top Bar with Logo and Skip Action
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: hPadding,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Brain icon badge & app name
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: isNarrow ? 30 : 34,
                            height: isNarrow ? 30 : 34,
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(9),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.22,
                                  ),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.psychology_rounded,
                              color: Colors.white,
                              size: isNarrow ? 18 : 20,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'RecallAI',
                              style: AppTypography.of(context).titleMedium!
                                  .copyWith(
                                    color: AppColors.of(
                                      context,
                                    ).primaryDarkAccent,
                                    fontWeight: FontWeight.w800,
                                    fontSize: isNarrow ? 15 : 17,
                                    letterSpacing: -0.4,
                                  ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Accessible Skip Button
                    Semantics(
                      button: true,
                      label: 'Skip onboarding',
                      child: TextButton(
                        onPressed: _finishOnboarding,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.of(context).textSecondary,
                          minimumSize: const Size(44, 40),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Skip',
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Main PageView with Hero Graphics & Content
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                    ref.read(onboardingPageIndexProvider.notifier).state =
                        index;
                  },
                  itemBuilder: (context, index) {
                    final item = _pages[index];
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompactHeight = constraints.maxHeight < 460;
                        final outerCircleSize = isCompactHeight
                            ? (isNarrow ? 130.0 : 150.0)
                            : (isNarrow ? 160.0 : 200.0);
                        final innerCircleSize = outerCircleSize * 0.58;
                        final iconSize = outerCircleSize * 0.28;
                        final spacing = isCompactHeight
                            ? AppSpacing.sm
                            : (isNarrow ? AppSpacing.md : AppSpacing.lg);
                        final slidePadding = isNarrow
                            ? AppSpacing.md
                            : AppSpacing.xl;

                        return Center(
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: EdgeInsets.symmetric(
                              horizontal: slidePadding,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Refined Brand-Consistent Graphic Card
                                Container(
                                  width: outerCircleSize,
                                  height: outerCircleSize,
                                  decoration: BoxDecoration(
                                    color: AppColors.of(
                                      context,
                                    ).tintedSurface(item.lightColor),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: item.accentColor.withValues(
                                        alpha: 0.18,
                                      ),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Center(
                                    child: Container(
                                      width: innerCircleSize,
                                      height: innerCircleSize,
                                      decoration: BoxDecoration(
                                        color: AppColors.of(
                                          context,
                                        ).foreground(item.accentColor),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: item.accentColor.withValues(
                                              alpha: 0.28,
                                            ),
                                            blurRadius: 22,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        item.icon,
                                        size: iconSize,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: spacing),

                                // Heading
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    item.title,
                                    style:
                                        (isCompactHeight
                                                ? AppTypography.of(
                                                    context,
                                                  ).titleLarge!
                                                : AppTypography.of(
                                                    context,
                                                  ).headlineLarge!)
                                            .copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.of(
                                                context,
                                              ).textPrimary,
                                              letterSpacing: -0.4,
                                              height: 1.25,
                                            ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),

                                // Description
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 360,
                                  ),
                                  child: Text(
                                    item.subtitle,
                                    style: AppTypography.of(context).bodyMedium!
                                        .copyWith(
                                          color: AppColors.of(
                                            context,
                                          ).textSecondary,
                                          fontSize: isCompactHeight
                                              ? 13.0
                                              : (isNarrow ? 13.5 : 15),
                                          height: 1.45,
                                          fontWeight: FontWeight.w400,
                                        ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),

              // Bottom Navigation & Indicators
              Padding(
                padding: EdgeInsets.all(
                  isNarrow ? AppSpacing.md : AppSpacing.lg,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    children: [
                      // Dot Indicators in Brand Palette
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          _pages.length,
                          (index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeInOut,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: _currentPage == index
                                ? (isNarrow ? 22 : 26)
                                : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _currentPage == index
                                  ? AppColors.primary
                                  : AppColors.of(context).border,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        height: isNarrow ? AppSpacing.md : AppSpacing.lg,
                      ),

                      // Controls Row: Back and Next / Get Started
                      Row(
                        children: [
                          if (_currentPage > 0) ...[
                            Expanded(
                              flex: 1,
                              child: AppButton.outline(
                                label: 'Back',
                                height: isNarrow ? 48 : 52,
                                onPressed: () {
                                  _pageController.previousPage(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                  );
                                },
                              ),
                            ),
                            SizedBox(
                              width: isNarrow ? AppSpacing.xs : AppSpacing.md,
                            ),
                          ],
                          Expanded(
                            flex: 2,
                            child: AppButton(
                              label: isLastPage ? 'Get Started' : 'Next',
                              icon: isLastPage
                                  ? Icons.arrow_forward_rounded
                                  : null,
                              height: isNarrow ? 48 : 52,
                              backgroundColor: AppColors.primary,
                              textColor: Colors.white,
                              onPressed: () {
                                if (isLastPage) {
                                  _finishOnboarding();
                                } else {
                                  _pageController.nextPage(
                                    duration: const Duration(milliseconds: 300),
                                    curve: Curves.easeInOut,
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _OnboardingItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final Color lightColor;

  const _OnboardingItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.lightColor,
  });
}
