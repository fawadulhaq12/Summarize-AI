import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../tasks/domain/models/task_model.dart';
import '../../../tasks/presentation/providers/tasks_provider.dart';

class DailyStudyGoalsScreen extends ConsumerStatefulWidget {
  const DailyStudyGoalsScreen({super.key});

  @override
  ConsumerState<DailyStudyGoalsScreen> createState() =>
      _DailyStudyGoalsScreenState();
}

class _DailyStudyGoalsScreenState extends ConsumerState<DailyStudyGoalsScreen> {
  String _selectedFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final tasksState = ref.watch(tasksNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      appBar: AppTransparentAppBar(
        title: "Today's Study Goals",
        fallbackRouteName: RouteNames.study,
        actions: [
          IconButton(
            tooltip: 'Add Goal',
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.of(context).primaryAccent,
            ),
            onPressed: () => _showAddGoalDialog(context),
          ),
        ],
      ),
      body: tasksState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Builder(
              builder: (context) {
                final tasks = tasksState.tasks;
                final totalCount = tasks.length;
                final completedCount = tasks.where((t) => t.isCompleted).length;
                final progress = totalCount > 0
                    ? completedCount / totalCount
                    : 0.0;

                List<TaskModel> filteredTasks = tasks;
                if (_selectedFilter == 'pending') {
                  filteredTasks = tasks.where((t) => !t.isCompleted).toList();
                } else if (_selectedFilter == 'completed') {
                  filteredTasks = tasks.where((t) => t.isCompleted).toList();
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Daily Progress Hero Card
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: AppSpacing.roundedLg,
                          boxShadow: AppSpacing.subtleShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.track_changes_rounded,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Daily Study Target',
                                      style: AppTypography.of(context)
                                          .titleMedium!
                                          .copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.of(
                                      context,
                                    ).surface.withValues(alpha: 0.2),
                                    borderRadius: AppSpacing.roundedFull,
                                  ),
                                  child: Text(
                                    '$completedCount / $totalCount Done',
                                    style: AppTypography.of(context).labelSmall!
                                        .copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: AppSpacing.roundedFull,
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 8,
                                backgroundColor: AppColors.of(
                                  context,
                                ).surface.withValues(alpha: 0.25),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              progress >= 1.0
                                  ? '🎉 Fantastic work! You crushed all of today\'s learning goals!'
                                  : 'Complete today\'s chapter reading and spaced recall sessions.',
                              style: AppTypography.of(context).bodySmall!
                                  .copyWith(
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // Filter Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChip(
                              label: 'All Goals ($totalCount)',
                              isSelected: _selectedFilter == 'all',
                              onTap: () =>
                                  setState(() => _selectedFilter = 'all'),
                            ),
                            const SizedBox(width: 8),
                            _FilterChip(
                              label: 'Pending (${totalCount - completedCount})',
                              isSelected: _selectedFilter == 'pending',
                              onTap: () =>
                                  setState(() => _selectedFilter = 'pending'),
                            ),
                            const SizedBox(width: 8),
                            _FilterChip(
                              label: 'Completed ($completedCount)',
                              isSelected: _selectedFilter == 'completed',
                              onTap: () =>
                                  setState(() => _selectedFilter = 'completed'),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // Goals List
                      if (filteredTasks.isEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.all(AppSpacing.xxl),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(
                                  Icons.done_all_rounded,
                                  size: 48,
                                  color: AppColors.of(
                                    context,
                                  ).textTertiary.withValues(alpha: 0.5),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  _selectedFilter == 'completed'
                                      ? 'No completed goals yet'
                                      : 'No pending goals for today',
                                  style: AppTypography.of(context).titleMedium!
                                      .copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ] else ...[
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredTasks.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) {
                            final goal = filteredTasks[index];
                            return _GoalCard(
                              goal: goal,
                              onToggle: () {
                                ref
                                    .read(tasksNotifierProvider.notifier)
                                    .toggleTaskCompleted(goal.id);
                              },
                              onDelete: () {
                                ref
                                    .read(tasksNotifierProvider.notifier)
                                    .deleteTask(goal.id);
                              },
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddGoalDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Goal'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
    );
  }

  void _showAddGoalDialog(BuildContext context) {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String category = 'Chapter Reading';
    TaskPriority priority = TaskPriority.medium;

    final categories = [
      'Chapter Reading',
      'Topic Revision',
      'MCQ Practice',
      'Flashcards',
      'General Study',
    ];

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(
              'New Daily Study Goal',
              style: AppTypography.of(context).titleMedium!,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Goal Title *',
                      hintText: 'e.g. Read Chapter 2 on Pharmacokinetics',
                    ),
                    autofocus: true,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Details (optional)',
                      hintText: 'e.g. Focus on first-pass metabolism',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Category',
                    style: AppTypography.of(
                      context,
                    ).bodySmall!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    items: categories
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => category = val);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Priority',
                    style: AppTypography.of(
                      context,
                    ).bodySmall!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: TaskPriority.values.where((p) => p != TaskPriority.none).map((p) {
                      final isSelected = priority == p;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(p.label),
                          selected: isSelected,
                          selectedColor: p.color.withValues(alpha: 0.2),
                          onSelected: (_) => setState(() => priority = p),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  Navigator.of(dialogCtx).pop();
                  ref
                      .read(tasksNotifierProvider.notifier)
                      .createTask(
                        title: title,
                        description: descCtrl.text.trim().isEmpty
                            ? null
                            : descCtrl.text.trim(),
                        category: category,
                        priority: priority,
                        dueDate: DateTime.now(),
                      );
                },
                child: const Text('Add Goal'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.roundedFull,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : AppColors.of(context).surface,
          borderRadius: AppSpacing.roundedFull,
          border: Border.all(
            color: isSelected
                ? AppColors.primary
                : AppColors.of(context).border,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.of(context).labelSmall!.copyWith(
            color: isSelected
                ? Colors.white
                : AppColors.of(context).textPrimary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final TaskModel goal;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const _GoalCard({
    required this.goal,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(
          color: goal.isCompleted
              ? AppColors.of(context).success.withValues(alpha: 0.3)
              : AppColors.of(context).border,
        ),
        boxShadow: AppSpacing.subtleShadow,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Row(
        children: [
          Checkbox(
            value: goal.isCompleted,
            activeColor: AppColors.of(context).success,
            onChanged: (_) => onToggle(),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  goal.title,
                  style: AppTypography.of(context).titleSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    decoration: goal.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                    color: goal.isCompleted
                        ? AppColors.of(context).textTertiary
                        : AppColors.of(context).textPrimary,
                  ),
                ),
                if (goal.description != null &&
                    goal.description!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    goal.description!,
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.of(context).surfaceSubtle,
                        borderRadius: AppSpacing.roundedSm,
                      ),
                      child: Text(
                        goal.category,
                        style: AppTypography.of(context).labelSmall!.copyWith(
                          color: AppColors.of(context).textSecondary,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: goal.priority.color.withValues(alpha: 0.12),
                        borderRadius: AppSpacing.roundedSm,
                      ),
                      child: Text(
                        goal.priority.label,
                        style: AppTypography.of(context).labelSmall!.copyWith(
                          color: goal.priority.color,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: AppColors.of(context).textTertiary,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
