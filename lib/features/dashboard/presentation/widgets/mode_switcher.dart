import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../profile/domain/models/user_experience_mode.dart';
import '../../../profile/presentation/providers/experience_mode_provider.dart';

class ModeSwitcher extends ConsumerWidget {
  final UserExperienceMode? currentMode;
  final ValueChanged<UserExperienceMode>? onModeChanged;

  const ModeSwitcher({super.key, this.currentMode, this.onModeChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeMode = currentMode ?? ref.watch(experienceModeProvider);
    final notifier = ref.read(experienceModeProvider.notifier);

    void handleTap(UserExperienceMode mode) {
      if (onModeChanged != null) {
        onModeChanged!(mode);
      } else {
        notifier.setMode(mode);
      }
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.of(context).background,
        borderRadius: AppSpacing.roundedFull,
        border: Border.all(color: AppColors.of(context).border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPill(
            context: context,
            label: 'Study',
            icon: Icons.school_rounded,
            isSelected: activeMode == UserExperienceMode.study,
            onTap: () => handleTap(UserExperienceMode.study),
          ),
          _buildPill(
            context: context,
            label: 'Work',
            icon: Icons.business_center_rounded,
            isSelected: activeMode == UserExperienceMode.work,
            onTap: () => handleTap(UserExperienceMode.work),
          ),
        ],
      ),
    );
  }

  Widget _buildPill({
    required BuildContext context,
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.of(context).surface
              : Colors.transparent,
          borderRadius: AppSpacing.roundedFull,
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected
                  ? AppColors.of(context).primaryAccent
                  : AppColors.of(context).textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTypography.of(context).labelSmall!.copyWith(
                color: isSelected
                    ? AppColors.of(context).textPrimary
                    : AppColors.of(context).textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
