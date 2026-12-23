import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/entities/notification_entity.dart';

class NotificationFilters extends StatelessWidget {
  const NotificationFilters({
    super.key,
    required this.activeFilter,
    required this.onFilterChanged,
    required this.unreadCount,
  });
  final NotificationFilter activeFilter;
  final ValueChanged<NotificationFilter> onFilterChanged;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in NotificationFilter.values) ...[
            if (filter != NotificationFilter.all) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(
                filter == NotificationFilter.unread
                    ? 'Unread ($unreadCount)'
                    : '${filter.name[0].toUpperCase()}${filter.name.substring(1)}',
              ),
              selected: activeFilter == filter,
              onSelected: (_) => onFilterChanged(filter),
              selectedColor: AppColors.primary,
              backgroundColor: colors.surface,
              labelStyle: AppTypography.of(context).labelLarge!.copyWith(
                color: activeFilter == filter
                    ? Colors.white
                    : colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              side: BorderSide(
                color: activeFilter == filter
                    ? AppColors.primary
                    : colors.border,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: AppSpacing.roundedFull,
              ),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
          ],
        ],
      ),
    );
  }
}
