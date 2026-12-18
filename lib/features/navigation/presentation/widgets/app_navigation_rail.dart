import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/router/route_paths.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

class AppNavigationRail extends ConsumerWidget {
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool isExtended;

  const AppNavigationRail({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
    this.isExtended = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authNotifierProvider).value;
    final currentRoute = GoRouterState.of(context).uri.path;

    if (!isExtended) {
      // Tablet Compact Rail
      return NavigationRail(
        selectedIndex: currentIndex,
        onDestinationSelected: onDestinationSelected,
        backgroundColor: AppColors.of(context).surface,
        indicatorColor: AppColors.of(context).primaryLight,
        labelType: NavigationRailLabelType.all,
        leading: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: AppSpacing.roundedSm,
            ),
            child: const Icon(
              Icons.psychology_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
        destinations: [
          NavigationRailDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(
              Icons.home_rounded,
              color: AppColors.of(context).primaryAccent,
            ),
            label: Text('Home'),
          ),
          NavigationRailDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(
              Icons.school_rounded,
              color: AppColors.of(context).primaryAccent,
            ),
            label: Text('Study'),
          ),
          NavigationRailDestination(
            icon: Icon(Icons.check_box_outlined),
            selectedIcon: Icon(
              Icons.check_box_rounded,
              color: AppColors.of(context).primaryAccent,
            ),
            label: Text('Tasks'),
          ),
          NavigationRailDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(
              Icons.folder_rounded,
              color: AppColors.of(context).primaryAccent,
            ),
            label: Text('Library'),
          ),
        ],
      );
    }

    // Desktop Full Sidebar (Matches Screen 22)
    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        border: Border(
          right: BorderSide(color: AppColors.of(context).border, width: 1),
        ),
      ),
      child: Column(
        children: [
          // Logo Header
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: AppSpacing.roundedSm,
                  ),
                  child: const Icon(
                    Icons.psychology_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'RecallAI',
                  style: AppTypography.of(context).headlineMedium!.copyWith(
                    color: AppColors.of(context).primaryAccent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),

          // Navigation Links
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              children: [
                _SidebarItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  isSelected: currentIndex == 0,
                  onTap: () => onDestinationSelected(0),
                ),
                _SidebarItem(
                  icon: Icons.school_outlined,
                  label: 'Study',
                  isSelected: currentIndex == 1,
                  onTap: () => onDestinationSelected(1),
                ),
                _SidebarItem(
                  icon: Icons.check_box_outlined,
                  label: 'Tasks',
                  isSelected: currentIndex == 2,
                  onTap: () => onDestinationSelected(2),
                ),
                _SidebarItem(
                  icon: Icons.folder_outlined,
                  label: 'Library',
                  isSelected: currentIndex == 3,
                  onTap: () => onDestinationSelected(3),
                ),
                _SidebarItem(
                  icon: Icons.insights_rounded,
                  label: 'Analytics',
                  isSelected: currentRoute == RoutePaths.analytics,
                  onTap: () => context.goNamed(RouteNames.analytics),
                ),
                _SidebarItem(
                  icon: Icons.find_in_page_outlined,
                  label: 'Plagiarism',
                  isSelected: currentRoute == RoutePaths.plagiarism,
                  onTap: () => context.goNamed(RouteNames.plagiarism),
                ),
                _SidebarItem(
                  icon: Icons.notifications_none_rounded,
                  label: 'Notifications',
                  isSelected: currentRoute == RoutePaths.notifications,
                  onTap: () => context.goNamed(RouteNames.notifications),
                ),
                _SidebarItem(
                  icon: Icons.settings_outlined,
                  label: 'Settings',
                  isSelected: currentRoute == RoutePaths.settings,
                  onTap: () => context.goNamed(RouteNames.settings),
                ),
              ],
            ),
          ),

          // User Footer
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.of(context).border, width: 1),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.of(context).primaryLight,
                  backgroundImage: user?.avatarUrl != null
                      ? CachedNetworkImageProvider(user!.avatarUrl!)
                      : null,
                  child: user?.avatarUrl == null
                      ? Icon(
                          Icons.person,
                          color: AppColors.of(context).primaryAccent,
                          size: 20,
                        )
                      : null,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        user?.fullName ?? 'Alex Johnson',
                        style: AppTypography.of(context).titleSmall!.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        (user?.profileType?.name ?? 'student').toUpperCase(),
                        style: AppTypography.of(context).labelSmall!.copyWith(
                          fontSize: 10,
                          color: AppColors.of(context).primaryAccent,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.logout_rounded,
                    size: 18,
                    color: AppColors.of(context).textSecondary,
                  ),
                  onPressed: () async {
                    await ref.read(authNotifierProvider.notifier).signOut();
                    if (context.mounted) {
                      context.goNamed(RouteNames.login);
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.of(context).primaryLight
            : Colors.transparent,
        borderRadius: AppSpacing.roundedMd,
      ),
      child: ListTile(
        onTap: onTap,
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.roundedMd),
        leading: Icon(
          icon,
          color: isSelected
              ? AppColors.of(context).primaryAccent
              : AppColors.of(context).textSecondary,
          size: 20,
        ),
        title: Text(
          label,
          style: AppTypography.of(context).titleSmall!.copyWith(
            color: isSelected
                ? AppColors.of(context).primaryAccent
                : AppColors.of(context).textSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
