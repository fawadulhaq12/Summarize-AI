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

  final List<_OnboardingItem> _pages = const [
    _OnboardingItem(
      title: 'Summarize Documents',
      subtitle:
          'Get instant AI summaries, key takeaways, and conceptual highlights from PDFs, DOCX, and notes in seconds.',
      icon: Icons.auto_stories_rounded,
      accentColor: Color(0xFF4355F5),
      lightColor: Color(0xFFEEF2FF),
    ),
    _OnboardingItem(
      title: 'Generate Practice Questions',
      subtitle:
          'Transform lengthy study material into active recall MCQs, flashcards, and conceptual quizzes.',
      icon: Icons.psychology_rounded,
      accentColor: Color(0xFF8B5CF6),
      lightColor: Color(0xFFF5F3FF),
    ),
    _OnboardingItem(
      title: 'Check Document Similarity',
      subtitle:
          'Scan and compare research papers with online sources to verify uniqueness and academic integrity.',
      icon: Icons.find_in_page_rounded,
      accentColor: Color(0xFF0284C7),
      lightColor: Color(0xFFE0F2FE),
    ),
    _OnboardingItem(
      title: 'Manage Tasks & Study Sessions',
      subtitle:
          'Organize study goals, track your streak, and receive intelligent reminders for spaced repetition.',
      icon: Icons.task_alt_rounded,
      accentColor: Color(0xFF16A34A),
      lightColor: Color(0xFFDCFCE7),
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
      body: Column(
        children: [
          // Top Bar with Skip Button
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Brain icon badge
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        borderRadius: AppSpacing.roundedSm,
                      ),
                      child: const Icon(
                        Icons.psychology_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'RecallAI',
                      style: AppTypography.titleMedium.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: _finishOnboarding,
                  child: Text(
                    'Skip',
                    style: AppTypography.titleSmall.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Main PageView
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: _pages.length,
              onPageChanged: (index) {
                setState(() {
                  _currentPage = index;
                });
                ref.read(onboardingPageIndexProvider.notifier).state = index;
              },
              itemBuilder: (context, index) {
                final item = _pages[index];
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxHeight < 460;
                    final outerCircleSize = isCompact ? 160.0 : 220.0;
                    final innerCircleSize = isCompact ? 96.0 : 130.0;
                    final iconSize = isCompact ? 48.0 : 64.0;
                    final spacing = isCompact ? AppSpacing.md : AppSpacing.xl;

                    return Center(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Decorative graphic card
                            Container(
                              width: outerCircleSize,
                              height: outerCircleSize,
                              decoration: BoxDecoration(
                                color: item.lightColor,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Container(
                                  width: innerCircleSize,
                                  height: innerCircleSize,
                                  decoration: BoxDecoration(
                                    color: item.accentColor,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: item.accentColor.withValues(
                                          alpha: 0.35,
                                        ),
                                        blurRadius: 24,
                                        offset: const Offset(0, 10),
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

                            Text(
                              item.title,
                              style:
                                  (isCompact
                                          ? AppTypography.titleLarge
                                          : AppTypography.headlineMedium)
                                      .copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 380),
                              child: Text(
                                item.subtitle,
                                style: AppTypography.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                  height: 1.4,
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
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                children: [
                  // Dot Indicators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _pages.length,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == index ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _currentPage == index
                              ? AppColors.primary
                              : const Color(0xFFD5DCF8),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  // Controls Row: Back and Next / Get Started
                  Row(
                    children: [
                      if (_currentPage > 0) ...[
                        Expanded(
                          flex: 1,
                          child: AppButton.outline(
                            label: 'Back',
                            onPressed: () {
                              _pageController.previousPage(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeInOut,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                      ],
                      Expanded(
                        flex: 2,
                        child: AppButton(
                          label: isLastPage ? 'Get Started' : 'Next',
                          icon: isLastPage ? Icons.arrow_forward_rounded : null,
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
