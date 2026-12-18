import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/models/action_item_model.dart';

class ActionItemCard extends StatelessWidget {
  final ActionItem item;
  final ValueChanged<bool?> onSelected;
  final ValueChanged<ActionItem> onEdit;

  const ActionItemCard({
    super.key,
    required this.item,
    required this.onSelected,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    Color priorityColor;
    switch (item.priority) {
      case ActionItemPriority.high:
        priorityColor = AppColors.of(context).error;
        break;
      case ActionItemPriority.medium:
        priorityColor = AppColors.of(context).warning;
        break;
      case ActionItemPriority.low:
        priorityColor = AppColors.of(context).success;
        break;
    }

    final isConverted = item.isConverted;

    return Container(
      decoration: BoxDecoration(
        color: isConverted
            ? AppColors.of(context).background.withValues(alpha: 0.6)
            : AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(
          color: item.isSelected && !isConverted
              ? AppColors.primary
              : AppColors.of(context).border,
          width: item.isSelected && !isConverted ? 1.5 : 1,
        ),
        boxShadow: isConverted ? null : AppSpacing.subtleShadow,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Checkbox for selection (if not already converted)
              if (!isConverted)
                Checkbox(
                  value: item.isSelected,
                  onChanged: onSelected,
                  activeColor: AppColors.of(context).primaryAccent,
                )
              else
                Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.of(context).success,
                    size: 20,
                  ),
                ),
              const SizedBox(width: AppSpacing.xs),

              // Title and Description
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: AppTypography.of(context).titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                        decoration: isConverted
                            ? TextDecoration.lineThrough
                            : null,
                        color: isConverted
                            ? AppColors.of(context).textSecondary
                            : AppColors.of(context).textPrimary,
                      ),
                    ),
                    if (item.description != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.description!,
                        style: AppTypography.of(context).bodySmall!.copyWith(
                          color: AppColors.of(context).textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Edit Button (if not already converted)
              if (!isConverted)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  tooltip: 'Edit Action Item',
                  onPressed: () => _showEditDialog(context),
                ),
            ],
          ),
          const SizedBox(height: 8),

          // Metadata Chips Row (Priority, Deadline, Source)
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // Priority Chip
                InkWell(
                  onTap: isConverted ? null : () => _cyclePriority(context),
                  borderRadius: AppSpacing.roundedFull,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: priorityColor.withValues(alpha: 0.12),
                      borderRadius: AppSpacing.roundedFull,
                      border: Border.all(
                        color: priorityColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.flag_rounded,
                          size: 11,
                          color: priorityColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${item.priority.label} Priority',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: priorityColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Deadline Chip (Tappable to pick date)
                InkWell(
                  onTap: isConverted ? null : () => _pickDeadline(context),
                  borderRadius: AppSpacing.roundedFull,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: item.deadline != null
                          ? AppColors.of(context).primaryLight
                          : AppColors.of(context).background,
                      borderRadius: AppSpacing.roundedFull,
                      border: Border.all(
                        color: item.deadline != null
                            ? AppColors.primary
                            : AppColors.of(context).border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 11,
                          color: item.deadline != null
                              ? AppColors.of(context).primaryAccent
                              : AppColors.of(context).textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          item.deadline != null
                              ? '${item.deadline!.month}/${item.deadline!.day}/${item.deadline!.year}'
                              : 'Set Deadline',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: item.deadline != null
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: item.deadline != null
                                ? AppColors.of(context).primaryAccent
                                : AppColors.of(context).textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: item.status.color.withValues(alpha: 0.1),
                    borderRadius: AppSpacing.roundedFull,
                  ),
                  child: Text(
                    item.status.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: item.status.color,
                    ),
                  ),
                ),

                // Source Reference if present
                if (item.sourceReference != null)
                  Text(
                    item.sourceReference!.label,
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      fontSize: 10,
                      color: AppColors.of(context).textTertiary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _cyclePriority(BuildContext context) {
    ActionItemPriority next;
    switch (item.priority) {
      case ActionItemPriority.low:
        next = ActionItemPriority.medium;
        break;
      case ActionItemPriority.medium:
        next = ActionItemPriority.high;
        break;
      case ActionItemPriority.high:
        next = ActionItemPriority.low;
        break;
    }
    onEdit(item.copyWith(priority: next));
  }

  Future<void> _pickDeadline(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: item.deadline ?? now.add(const Duration(days: 3)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (picked != null) {
      onEdit(item.copyWith(deadline: picked));
    }
  }

  void _showEditDialog(BuildContext context) {
    final titleController = TextEditingController(text: item.title);
    final descController = TextEditingController(text: item.description ?? '');

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Edit Action Item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: descController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newTitle = titleController.text.trim();
              if (newTitle.isNotEmpty) {
                onEdit(
                  item.copyWith(
                    title: newTitle,
                    description: descController.text.trim().isEmpty
                        ? null
                        : descController.text.trim(),
                  ),
                );
              }
              Navigator.of(dialogCtx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
