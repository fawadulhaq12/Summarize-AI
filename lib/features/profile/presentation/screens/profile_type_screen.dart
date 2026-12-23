import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../authentication/domain/entities/user_entity.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../providers/profile_provider.dart';

class ProfileTypeScreen extends ConsumerWidget {
  const ProfileTypeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedType = ref.watch(selectedProfileTypeProvider);
    final isLoading = ref.watch(profileUpdateLoadingProvider);

    return AppScaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xl,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header Badge
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.of(context).primaryLight,
                      borderRadius: AppSpacing.roundedMd,
                    ),
                    child: Icon(
                      Icons.tune_rounded,
                      color: AppColors.of(context).primaryAccent,
                      size: 30,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Heading & Subtitle
                Text(
                  'Select Profile Type',
                  style: AppTypography.of(
                    context,
                  ).headlineLarge!.copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Customize your Summarize AI workflow and study algorithms',
                  style: AppTypography.of(context).bodyMedium!.copyWith(
                    color: AppColors.of(context).textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),

                // Card 1: Student
                _ProfileOptionCard(
                  title: 'Student',
                  badge: 'ACADEMIC FOCUS',
                  icon: Icons.school_rounded,
                  iconColor: AppColors.of(
                    context,
                  ).foreground(const Color(0xFF4355F5)),
                  isSelected: selectedType == ProfileType.student,
                  onTap: () {
                    ref.read(selectedProfileTypeProvider.notifier).state =
                        ProfileType.student;
                  },
                  features: const [
                    'Study for exams & tests',
                    'Understand complex concepts',
                    'Practice MCQs & flashcards',
                    'Stay organized with spaced repetition',
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Card 2: Professional
                _ProfileOptionCard(
                  title: 'Professional',
                  badge: 'PRODUCTIVITY FOCUS',
                  icon: Icons.business_center_rounded,
                  iconColor: AppColors.of(
                    context,
                  ).foreground(const Color(0xFF0284C7)),
                  isSelected: selectedType == ProfileType.professional,
                  onTap: () {
                    ref.read(selectedProfileTypeProvider.notifier).state =
                        ProfileType.professional;
                  },
                  features: const [
                    'Analyze documents & whitepapers',
                    'Summarize lengthy business reports',
                    'Learn new industry skills rapidly',
                    'Improve research productivity',
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),

                // Continue Button
                AppButton(
                  label: 'Continue to Dashboard',
                  icon: Icons.arrow_forward_rounded,
                  isLoading: isLoading,
                  onPressed: () async {
                    if (selectedType == null) return;
                    ref.read(profileUpdateLoadingProvider.notifier).state =
                        true;
                    try {
                      await ref
                          .read(authNotifierProvider.notifier)
                          .updateProfileType(selectedType);
                      if (context.mounted) {
                        context.goNamed(RouteNames.home);
                      }
                    } catch (e) {
                      if (context.mounted) {
                        context.showSnackBar(e.toString(), isError: true);
                      }
                    } finally {
                      ref.read(profileUpdateLoadingProvider.notifier).state =
                          false;
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileOptionCard extends StatelessWidget {
  final String title;
  final String badge;
  final IconData icon;
  final Color iconColor;
  final bool isSelected;
  final VoidCallback onTap;
  final List<String> features;

  const _ProfileOptionCard({
    required this.title,
    required this.badge,
    required this.icon,
    required this.iconColor,
    required this.isSelected,
    required this.onTap,
    required this.features,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      borderColor: isSelected
          ? AppColors.primary
          : AppColors.of(context).border,
      borderWidth: isSelected ? 2.0 : 1.0,
      backgroundColor: isSelected
          ? AppColors.of(context).tintedSurface(const Color(0xFFF6F8FF))
          : AppColors.of(context).surface,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.of(context).primaryLight
                      : AppColors.of(
                          context,
                        ).tintedSurface(const Color(0xFFF1F5F9)),
                  borderRadius: AppSpacing.roundedSm,
                ),
                child: Icon(
                  icon,
                  color: isSelected
                      ? AppColors.of(context).primaryAccent
                      : iconColor,
                  size: 28,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      badge,
                      style: AppTypography.of(context).labelSmall!.copyWith(
                        color: isSelected
                            ? AppColors.of(context).primaryAccent
                            : AppColors.of(context).textTertiary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: AppTypography.of(context).titleLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isSelected
                            ? AppColors.of(context).primaryDarkAccent
                            : AppColors.of(context).textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.of(context).border,
                    width: 2,
                  ),
                  color: isSelected ? AppColors.primary : Colors.transparent,
                ),
                child: isSelected
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(color: AppColors.of(context).border),
          const SizedBox(height: AppSpacing.sm),
          ...features.map(
            (feat) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 16,
                    color: isSelected
                        ? AppColors.of(context).primaryAccent
                        : AppColors.of(context).success,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      feat,
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: isSelected
                            ? AppColors.of(context).textPrimary
                            : AppColors.of(context).textSecondary,
                        fontWeight: isSelected
                            ? FontWeight.w500
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
