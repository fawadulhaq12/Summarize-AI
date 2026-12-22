import '../../../../core/widgets/app_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../tasks/domain/models/task_model.dart';
import '../../../tasks/presentation/screens/tasks_screen.dart';
import '../../../tasks/presentation/providers/tasks_provider.dart';

class BookStudyPlannerCard extends ConsumerWidget {
  const BookStudyPlannerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasksState = ref.watch(tasksNotifierProvider);
    final tasks = tasksState.pendingToday.take(3);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedLg,
        border: Border.all(color: AppColors.of(context).border),
        boxShadow: AppSpacing.subtleShadow,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFD1FAE5),
                  borderRadius: AppSpacing.roundedSm,
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: Color(0xFF059669),
                  size: 20,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Book Study Planner',
                      style: AppTypography.of(
                        context,
                      ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Paced study',
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.of(
                    context,
                  ).tintedSurface(const Color(0xFFEFF6FF)),
                  borderRadius: AppSpacing.roundedFull,
                  border: Border.all(color: const Color(0xFFBFDBFE)),
                ),
                child: const Text(
                  'Active Pacing',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2563EB),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Active Book Progress Banner
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.of(context).background,
              borderRadius: AppSpacing.roundedMd,
              border: Border.all(
                color: AppColors.of(context).border.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '📘 Pharmacology & Therapeutics (480 pgs)',
                        style: AppTypography.of(context).titleSmall!.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      'Day 4 of 14',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.of(context).primaryAccent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: const LinearProgressIndicator(
                    value: 0.45,
                    backgroundColor: Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Today: Chapter 3 • Drug Receptors & First-Pass Clearance (~35 mins)',
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    color: AppColors.of(context).textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Today's Book Study Tasks
          Text(
            "Today's Book Tasks",
            style: AppTypography.of(
              context,
            ).titleSmall!.copyWith(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: AppSpacing.xs),

          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Text(
                tasksState.isLoading
                    ? 'Loading tasks…'
                    : tasksState.error != null
                    ? 'Couldn’t refresh today’s tasks.'
                    : 'No pending tasks for today. Create a plan or summarize a new chapter!',
                style: AppTypography.of(context).bodySmall!.copyWith(
                  color: AppColors.of(context).textSecondary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            ...tasks.map((task) {
              return InkWell(
                onTap: () => TaskDetailsScreen.open(context, task.id),
                borderRadius: AppSpacing.roundedSm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    children: [
                      Semantics(
                        button: true,
                        label: 'Mark complete',
                        child: InkWell(
                          onTap:
                              tasksState.busy.contains(task.id) ||
                                  tasksState.isLoading
                              ? null
                              : () async {
                                  try {
                                    await ref
                                        .read(tasksNotifierProvider.notifier)
                                        .setTaskCompleted(task.id, true);
                                  } catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showFeedback(
                                        taskErrorMessage(error),
                                        tone: FeedbackTone.error,
                                      );
                                    }
                                  }
                                },
                          child: Icon(
                            task.isCompleted
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: task.isCompleted
                                ? AppColors.of(context).success
                                : AppColors.of(context).textTertiary,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          task.title,
                          style: AppTypography.of(context).bodyMedium!.copyWith(
                            fontSize: 13,
                            color: task.isCompleted
                                ? AppColors.of(context).textTertiary
                                : AppColors.of(context).textPrimary,
                            decoration: task.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (task.assignedCategory case final category?)
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: task.priority == TaskPriority.high
                                  ? AppColors.of(
                                      context,
                                    ).tintedSurface(const Color(0xFFFEE2E2))
                                  : AppColors.of(
                                      context,
                                    ).tintedSurface(const Color(0xFFFEF3C7)),
                              borderRadius: AppSpacing.roundedSm,
                            ),
                            child: Text(
                              category,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: task.priority == TaskPriority.high
                                    ? AppColors.of(
                                        context,
                                      ).foreground(const Color(0xFF991B1B))
                                    : AppColors.of(
                                        context,
                                      ).foreground(const Color(0xFF92400E)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),

          const SizedBox(height: AppSpacing.sm),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm),

          // Action Buttons
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: () {
                  context.pushNamed(RouteNames.dailyStudyGoals);
                },
                icon: const Icon(Icons.checklist_rounded, size: 16),
                label: const Text('View All Tasks'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.of(context).textSecondary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  context.pushNamed(
                    RouteNames.studyPlanSetup,
                    pathParameters: {'id': 'doc-1'},
                  );
                },
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('New Book Plan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 36),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
