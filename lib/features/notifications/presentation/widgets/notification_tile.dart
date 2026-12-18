import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/entities/notification_entity.dart';

class NotificationTile extends StatelessWidget {
  final NotificationEntity notification;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor, iconBg) = _getIconProps(notification.type);

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.of(context).error,
          borderRadius: AppSpacing.roundedMd,
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) => onDelete(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppSpacing.roundedMd,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: notification.isRead
                  ? AppColors.of(context).surface
                  : AppColors.of(
                      context,
                    ).tintedSurface(const Color(0xFFF3F6FF)),
              borderRadius: AppSpacing.roundedMd,
              border: Border.all(
                color: notification.isRead
                    ? AppColors.of(context).border
                    : AppColors.primary.withValues(alpha: 0.3),
              ),
              boxShadow: AppSpacing.subtleShadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              style: AppTypography.of(context).titleSmall!
                                  .copyWith(
                                    fontWeight: notification.isRead
                                        ? FontWeight.w600
                                        : FontWeight.w800,
                                    color: AppColors.of(context).textPrimary,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Text(
                            Formatters.timeAgo(notification.timestamp),
                            style: AppTypography.of(context).labelSmall!
                                .copyWith(
                                  color: AppColors.of(context).textTertiary,
                                  fontSize: 11,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notification.message,
                        style: AppTypography.of(context).bodySmall!.copyWith(
                          color: AppColors.of(context).textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!notification.isRead) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  (IconData, Color, Color) _getIconProps(NotificationType type) {
    switch (type) {
      case NotificationType.study:
        return (
          Icons.school_rounded,
          const Color(0xFF4355F5),
          const Color(0xFFEEF2FF),
        );
      case NotificationType.task:
        return (
          Icons.check_circle_rounded,
          const Color(0xFF16A34A),
          const Color(0xFFDCFCE7),
        );
      case NotificationType.document:
        return (
          Icons.description_rounded,
          const Color(0xFF0284C7),
          const Color(0xFFE0F2FE),
        );
      case NotificationType.system:
        return (
          Icons.campaign_rounded,
          const Color(0xFFF59E0B),
          const Color(0xFFFEF3C7),
        );
    }
  }
}
