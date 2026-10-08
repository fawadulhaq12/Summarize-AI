import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: onTap,
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.primaryLight,
          elevation: 0,
          height: 64,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            NavigationDestination(
              icon: const Icon(
                Icons.home_outlined,
                color: AppColors.textSecondary,
              ),
              selectedIcon: const Icon(
                Icons.home_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Home',
            ),
            NavigationDestination(
              icon: const Icon(
                Icons.folder_outlined,
                color: AppColors.textSecondary,
              ),
              selectedIcon: const Icon(
                Icons.folder_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Library',
            ),
            NavigationDestination(
              icon: const Icon(
                Icons.school_outlined,
                color: AppColors.textSecondary,
              ),
              selectedIcon: const Icon(
                Icons.school_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Study',
            ),
            NavigationDestination(
              icon: const Icon(
                Icons.psychology_outlined,
                color: AppColors.textSecondary,
              ),
              selectedIcon: const Icon(
                Icons.psychology_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Recall',
            ),
            NavigationDestination(
              icon: const Icon(
                Icons.person_outline_rounded,
                color: AppColors.textSecondary,
              ),
              selectedIcon: const Icon(
                Icons.person_rounded,
                color: AppColors.primaryDark,
              ),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
