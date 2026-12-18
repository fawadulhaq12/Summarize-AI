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
import '../../../notifications/presentation/providers/notifications_provider.dart';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authNotifierProvider).value;
    final unreadNotifs = ref.watch(unreadNotificationsCountProvider);
    final currentRoute = GoRouterState.of(context).uri.path;

    return Drawer(
      backgroundColor: AppColors.of(context).surface,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: Column(
          children: [
            // Drawer Header with User Profile
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.of(context).border,
                    width: 1,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: AppSpacing.roundedSm,
                        ),
                        child: const Icon(
                          Icons.psychology_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Summarize AI',
                          style: AppTypography.of(context).titleLarge!.copyWith(
                            color: AppColors.of(context).primaryAccent,
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: AppColors.of(context).primaryLight,
                        backgroundImage: user?.avatarUrl != null
                            ? CachedNetworkImageProvider(user!.avatarUrl!)
                            : null,
                        child: user?.avatarUrl == null
                            ? Icon(
                                Icons.person,
                                color: AppColors.of(context).primaryAccent,
                                size: 26,
                              )
                            : null,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.fullName ?? 'Alex Johnson',
                              style: AppTypography.of(context).titleMedium!
                                  .copyWith(fontWeight: FontWeight.w700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.email ?? 'alex.johnson@example.com',
                              style: AppTypography.of(context).bodySmall!
                                  .copyWith(
                                    color: AppColors.of(context).textSecondary,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.of(context).primaryLight,
                                borderRadius: AppSpacing.roundedSm,
                              ),
                              child: Text(
                                (user?.profileType?.name ?? 'student')
                                    .toUpperCase(),
                                style: AppTypography.of(context).labelSmall!
                                    .copyWith(
                                      color: AppColors.of(
                                        context,
                                      ).primaryAccent,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 10,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Navigation Items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.md,
                ),
                children: [
                  _DrawerTile(
                    icon: Icons.home_rounded,
                    label: 'Home',
                    isSelected: currentRoute == RoutePaths.home,
                    onTap: () => _navigate(context, RouteNames.home),
                  ),
                  _DrawerTile(
                    icon: Icons.folder_outlined,
                    label: 'Documents',
                    isSelected: currentRoute == RoutePaths.documents,
                    onTap: () => _navigate(context, RouteNames.documents),
                  ),
                  _DrawerTile(
                    icon: Icons.school_outlined,
                    label: 'Study',
                    isSelected: currentRoute == RoutePaths.study,
                    onTap: () => _navigate(context, RouteNames.study),
                  ),
                  _DrawerTile(
                    icon: Icons.insights_rounded,
                    label: 'Analytics',
                    isSelected: currentRoute == RoutePaths.analytics,
                    onTap: () => _navigate(context, RouteNames.analytics),
                  ),
                  _DrawerTile(
                    icon: Icons.notifications_none_rounded,
                    label: 'Notifications',
                    isSelected: currentRoute == RoutePaths.notifications,
                    badgeCount: unreadNotifs,
                    onTap: () => _navigate(context, RouteNames.notifications),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                    child: Divider(color: AppColors.of(context).border),
                  ),
                  _DrawerTile(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    isSelected: currentRoute == RoutePaths.settings,
                    onTap: () => _navigate(context, RouteNames.settings),
                  ),
                ],
              ),
            ),

            // Sign Out Option at Bottom
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: AppColors.of(context).border,
                    width: 1,
                  ),
                ),
              ),
              child: _DrawerTile(
                icon: Icons.logout_rounded,
                label: 'Sign Out',
                color: AppColors.of(context).error,
                isSelected: false,
                onTap: () async {
                  final navigator = Navigator.of(context);
                  navigator.pop(); // Close drawer first
                  final shouldSignOut = await showDialog<bool>(
                    context: context,
                    builder: (dialogCtx) => AlertDialog(
                      title: const Text('Sign Out'),
                      content: const Text(
                        'Are you sure you want to sign out of Summarize AI?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(true),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.of(context).error,
                          ),
                          child: const Text('Sign Out'),
                        ),
                      ],
                    ),
                  );

                  if (shouldSignOut == true && context.mounted) {
                    await ref.read(authNotifierProvider.notifier).signOut();
                    if (context.mounted) {
                      context.goNamed(RouteNames.login);
                    }
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigate(BuildContext context, String routeName) {
    Navigator.of(context).pop(); // Close drawer first
    context.goNamed(routeName);
  }
}

class _DrawerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final int? badgeCount;
  final Color? color;

  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.badgeCount,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = color ?? AppColors.primary;
    final inactiveColor = color ?? AppColors.of(context).textSecondary;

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
          color: isSelected ? activeColor : inactiveColor,
          size: 22,
        ),
        title: Text(
          label,
          style: AppTypography.of(context).titleSmall!.copyWith(
            color: isSelected ? activeColor : inactiveColor,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        trailing: (badgeCount != null && badgeCount! > 0)
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: AppSpacing.roundedFull,
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}
