import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../domain/models/recall_item_model.dart';
import '../providers/smart_recall_provider.dart';

class SmartRecallDashboardScreen extends ConsumerWidget {
  const SmartRecallDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefsAsync = ref.watch(smartRecallPreferencesProvider);
    final dueItemsAsync = ref.watch(smartRecallDueItemsProvider(null));
    final weakConceptsAsync = ref.watch(smartRecallWeakConceptsProvider);
    final allItemsAsync = ref.watch(smartRecallAllItemsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Smart Recall'),
        leading: const AppBackButton(fallbackRouteName: RouteNames.home),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune_rounded),
            tooltip: 'Notification Setup',
            onPressed: () {
              context.pushNamed(RouteNames.studyPlanSetup);
            },
          ),
        ],
      ),
      body: prefsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (prefs) {
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(smartRecallPreferencesProvider);
              ref.invalidate(smartRecallDueItemsProvider);
              ref.invalidate(smartRecallWeakConceptsProvider);
              ref.invalidate(smartRecallAllItemsProvider);
            },
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                // 1. Status & Control Banner
                _buildStatusBanner(context, ref, prefs),

                const SizedBox(height: AppSpacing.md),

                // 2. Overview Metrics Row
                allItemsAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (allItems) {
                    final dueToday = allItems.where((e) => e.isDueToday).length;
                    final pendingMcq = allItems
                        .where(
                          (e) =>
                              e.type == RecallItemType.mcqChallenge &&
                              !e.isCompleted,
                        )
                        .length;
                    final pendingCards = allItems
                        .where(
                          (e) =>
                              e.type == RecallItemType.flashcard &&
                              !e.isCompleted,
                        )
                        .length;

                    return _buildMetricsRow(
                      dueToday: dueToday,
                      pendingMcq: pendingMcq,
                      pendingCards: pendingCards,
                      dailyBudget: prefs.dailyNotificationCount,
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.lg),

                // 3. Concepts Due Today Section
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Today's Revision Queue",
                      style: AppTypography.titleMedium,
                    ),
                    dueItemsAsync.when(
                      loading: () => const SizedBox.shrink(),
                      error: (_, __) => const SizedBox.shrink(),
                      data: (due) => Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: AppSpacing.roundedSm,
                        ),
                        child: Text(
                          '${due.length} Due',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                dueItemsAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16.0),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (e, _) => Text('Error loading due items: $e'),
                  data: (dueItems) {
                    if (dueItems.isEmpty) {
                      return _buildEmptyState(
                        title: 'All Caught Up! 🎉',
                        message:
                            'No items are due for review right now. Upcoming notifications will trigger based on your schedule.',
                      );
                    }
                    return Column(
                      children: dueItems
                          .map((item) => _buildRecallCard(context, ref, item))
                          .toList(),
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.lg),

                // 4. Weak Concepts Section
                Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Weak Concepts to Reinforce',
                      style: AppTypography.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                weakConceptsAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (weakList) {
                    if (weakList.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: Text(
                            'No weak concepts detected. Great retention!',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: weakList
                          .map(
                            (item) => _buildWeakConceptCard(context, ref, item),
                          )
                          .toList(),
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.lg),

                // 5. Revision Schedule & Active Hours
                _buildScheduleInfoCard(context, prefs),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatusBanner(
    BuildContext context,
    WidgetRef ref,
    dynamic prefs,
  ) {
    final isPaused = prefs.isPaused;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: isPaused
            ? AppColors.warning.withValues(alpha: 0.1)
            : AppColors.primary.withValues(alpha: 0.08),
        borderRadius: AppSpacing.roundedLg,
        border: Border.all(
          color: isPaused
              ? AppColors.warning.withValues(alpha: 0.3)
              : AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: isPaused ? AppColors.warning : AppColors.primary,
            foregroundColor: Colors.white,
            radius: 20,
            child: Icon(
              isPaused
                  ? Icons.pause_circle_outline_rounded
                  : Icons.auto_awesome_rounded,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPaused
                      ? 'Smart Recall Paused'
                      : 'Adaptive Spaced Engine Active',
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isPaused
                      ? 'Reminders are paused. Tap Resume to continue.'
                      : '${prefs.dailyNotificationCount} reminders/day • ${prefs.learningMode.label}',
                  style: AppTypography.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: () {
              ref.read(smartRecallPreferencesProvider.notifier).togglePause();
            },
            icon: Icon(
              isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              size: 18,
            ),
            label: Text(isPaused ? 'Resume' : 'Pause'),
            style: TextButton.styleFrom(
              foregroundColor: isPaused ? AppColors.warning : AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsRow({
    required int dueToday,
    required int pendingMcq,
    required int pendingCards,
    required int dailyBudget,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildMetricTile(
            label: 'Due Today',
            value: '$dueToday',
            color: AppColors.primary,
            icon: Icons.today_rounded,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _buildMetricTile(
            label: 'Pending MCQs',
            value: '$pendingMcq',
            color: const Color(0xFF8B5CF6),
            icon: Icons.quiz_rounded,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _buildMetricTile(
            label: 'Flashcards',
            value: '$pendingCards',
            color: const Color(0xFFF59E0B),
            icon: Icons.style_rounded,
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.titleMedium.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: AppColors.textTertiary,
              fontSize: 10,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildRecallCard(
    BuildContext context,
    WidgetRef ref,
    RecallItemModel item,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: AppSpacing.roundedMd,
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: item.type.color.withValues(alpha: 0.12),
                    borderRadius: AppSpacing.roundedSm,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(item.type.icon, size: 13, color: item.type.color),
                      const SizedBox(width: 4),
                      Text(
                        item.type.label,
                        style: AppTypography.labelSmall.copyWith(
                          color: item.type.color,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.subjectName,
                    style: AppTypography.labelSmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  'Rep: ${item.repetitions}',
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textTertiary,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(item.title, style: AppTypography.titleSmall),
            const SizedBox(height: 4),
            Text(
              item.body,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Interval: ${item.intervalDays}d • Ease: ${item.easeFactor}x',
                  style: AppTypography.labelSmall.copyWith(
                    color: AppColors.textTertiary,
                    fontSize: 10,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _openReviewDialog(context, ref, item),
                  icon: const Icon(Icons.checklist_rounded, size: 14),
                  label: const Text('Review Now'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                    textStyle: AppTypography.labelSmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeakConceptCard(
    BuildContext context,
    WidgetRef ref,
    RecallItemModel item,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      elevation: 0,
      color: const Color(0xFFFEF2F2),
      shape: RoundedRectangleBorder(
        borderRadius: AppSpacing.roundedMd,
        side: const BorderSide(color: Color(0xFFFECACA)),
      ),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFFEE2E2),
          child: Icon(Icons.priority_high_rounded, color: AppColors.error),
        ),
        title: Text(item.title, style: AppTypography.titleSmall),
        subtitle: Text(
          '${item.subjectName} • ${item.body}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.bodySmall,
        ),
        trailing: OutlinedButton(
          onPressed: () => _openReviewDialog(context, ref, item),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: const BorderSide(color: AppColors.error),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            minimumSize: const Size(0, 30),
          ),
          child: const Text('Strengthen'),
        ),
      ),
    );
  }

  Widget _buildScheduleInfoCard(BuildContext context, dynamic prefs) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 18,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 8),
              Text(
                'Smart Notification Schedule',
                style: AppTypography.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Active Hours: ${prefs.activeHoursStartHour}:00 - ${prefs.activeHoursEndHour}:00\n'
            'Minimum Interval: ${prefs.minIntervalMinutes} minutes\n'
            'Quiet Hours: ${prefs.quietHoursEnabled ? "Protected (No late interruptions)" : "Disabled"}\n'
            'Adaptive Spaced Repetition: ${prefs.adaptiveRevisionEnabled ? "Enabled (SM-2 intervals)" : "Disabled"}',
            style: AppTypography.bodySmall.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({required String title, required String message}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              color: AppColors.success,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(title, style: AppTypography.titleMedium),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openReviewDialog(
    BuildContext context,
    WidgetRef ref,
    RecallItemModel item,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.type.label,
                      style: AppTypography.labelLarge.copyWith(
                        color: item.type.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      item.subjectName,
                      style: AppTypography.labelSmall.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(item.title, style: AppTypography.titleMedium),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: AppSpacing.roundedMd,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    item.body,
                    style: AppTypography.bodyMedium.copyWith(height: 1.5),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'How well do you remember this?',
                  style: AppTypography.labelMedium,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          ref
                              .read(smartRecallItemsNotifierProvider.notifier)
                              .submitReview(
                                itemId: item.id,
                                rating: RecallRating.again,
                              );
                          Navigator.pop(ctx);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                        ),
                        child: const Text(
                          'Again\n(1d)',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          ref
                              .read(smartRecallItemsNotifierProvider.notifier)
                              .submitReview(
                                itemId: item.id,
                                rating: RecallRating.hard,
                              );
                          Navigator.pop(ctx);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.warning,
                          side: const BorderSide(color: AppColors.warning),
                        ),
                        child: const Text(
                          'Hard\n(+1.2x)',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          ref
                              .read(smartRecallItemsNotifierProvider.notifier)
                              .submitReview(
                                itemId: item.id,
                                rating: RecallRating.good,
                              );
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text(
                          'Good\n(+2.5x)',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          ref
                              .read(smartRecallItemsNotifierProvider.notifier)
                              .submitReview(
                                itemId: item.id,
                                rating: RecallRating.easy,
                              );
                          Navigator.pop(ctx);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text(
                          'Easy\n(+3.5x)',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
