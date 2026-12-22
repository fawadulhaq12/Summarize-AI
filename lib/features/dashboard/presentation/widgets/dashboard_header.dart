import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_brand_mark.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';

class DashboardHeader extends ConsumerWidget {
  final String userName;
  final DateTime now;
  final String? avatarUrl;

  const DashboardHeader({
    super.key,
    required this.userName,
    required this.now,
    this.avatarUrl,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final accent = AppColors.strongAccent(colors);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final authUser = ref.watch(authNotifierProvider).value;
    final currentAvatarUrl = authUser?.avatarUrl ?? avatarUrl;

    final authName = authUser?.fullName.trim();
    final userFullName = (authName != null && authName.isNotEmpty)
        ? authName
        : userName.trim();
    final firstName = _extractFirstName(userFullName);
    final greetingText = firstName.isNotEmpty
        ? 'Hello, $firstName! 👋'
        : 'Hello! 👋';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // App Branding & Top Actions Row (Notifications & Profile)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  const AppBrandMark(size: 32),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Summarize AI',
                      style: AppTypography.of(context).titleMedium!.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: colors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            // Notification Icon & Profile Avatar in Top Bar
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () {
                    ref.invalidate(notificationsListProvider);
                    context.pushNamed(RouteNames.notifications);
                  },
                  tooltip: unreadCount == 0
                      ? 'Notifications'
                      : 'Notifications ($unreadCount unread)',
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.outlineVariant,
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(
                                0xFF171A16,
                              ).withValues(alpha: 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Icon(
                            Icons.notifications_none_rounded,
                            color: colors.onSurface,
                            size: 20,
                          ),
                        ),
                      ),
                      if (unreadCount > 0)
                        Positioned(
                          top: -2,
                          right: -2,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: colors.error,
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 16,
                              minHeight: 16,
                            ),
                            child: Text(
                              '$unreadCount',
                              style: TextStyle(
                                color: colors.onError,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                ),
                IconButton(
                  tooltip: 'Profile',
                  onPressed: () => context.pushNamed(RouteNames.profile),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  icon: Container(
                    width: 38,
                    height: 38,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: accent, width: 1.5),
                    ),
                    child: ProfileAvatar(
                      name: userFullName,
                      url: currentAvatarUrl,
                      size: 34,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          _getTimeOfDayGreeting(),
          style: AppTypography.of(context).bodySmall!.copyWith(
            color: colors.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          greetingText,
          style: AppTypography.of(context).headlineMedium!.copyWith(
            fontWeight: FontWeight.w800,
            color: colors.onSurface,
            fontSize: 22,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Ready to make today productive?',
          style: AppTypography.of(context).bodySmall!.copyWith(
            color: colors.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }

  String _extractFirstName(String name) {
    if (name.isEmpty) return '';
    final parts = name.split(RegExp(r'\s+'));
    return parts.first;
  }

  String _getTimeOfDayGreeting() {
    final hour = now.toLocal().hour;
    if (hour < 12) {
      return 'Good Morning,';
    } else if (hour < 17) {
      return 'Good Afternoon,';
    } else {
      return 'Good Evening,';
    }
  }
}
