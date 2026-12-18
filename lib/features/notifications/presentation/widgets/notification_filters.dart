import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/entities/notification_entity.dart';

class NotificationFilters extends StatelessWidget {
  final NotificationFilter activeFilter;
  final ValueChanged<NotificationFilter> onFilterChanged;

  const NotificationFilters({
    super.key,
    required this.activeFilter,
    required this.onFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: NotificationFilter.values.map((filter) {
          final isSelected = activeFilter == filter;
          final label = filter.name[0].toUpperCase() + filter.name.substring(1);

          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: ChoiceChip(
              label: Text(label),
              selected: isSelected,
              onSelected: (_) => onFilterChanged(filter),
              selectedColor: AppColors.primary,
              backgroundColor: AppColors.of(context).surface,
              labelStyle: AppTypography.of(context).labelMedium!.copyWith(
                color: isSelected
                    ? Colors.white
                    : AppColors.of(context).textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide(
                color: isSelected
                    ? AppColors.of(context).primaryAccent
                    : AppColors.of(context).border,
                width: 1,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: AppSpacing.roundedFull,
              ),
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 6,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
