import '../../../../core/widgets/app_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../smart_recall/domain/models/notification_preference_model.dart';
import '../../../smart_recall/domain/models/recall_item_model.dart';
import '../../../smart_recall/presentation/providers/smart_recall_provider.dart';

class TodaySmartRecallCard extends ConsumerWidget {
  const TodaySmartRecallCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dueItemsAsync = ref.watch(smartRecallDueItemsProvider(null));
    final prefsAsync = ref.watch(smartRecallPreferencesProvider);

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
                  color: AppColors.of(context).primaryLight,
                  borderRadius: AppSpacing.roundedSm,
                ),
                child: Icon(
                  Icons.psychology_rounded,
                  color: AppColors.of(context).primaryAccent,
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
                      "Today's Smart Recall",
                      style: AppTypography.of(
                        context,
                      ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Spaced recall',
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
              prefsAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, __) => const SizedBox.shrink(),
                data: (prefs) => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: prefs.isPaused
                        ? AppColors.of(context).warning.withValues(alpha: 0.15)
                        : AppColors.of(context).success.withValues(alpha: 0.15),
                    borderRadius: AppSpacing.roundedFull,
                  ),
                  child: Text(
                    prefs.isPaused ? 'Paused' : 'Spaced Repetition',
                    style: AppTypography.of(context).labelSmall!.copyWith(
                      color: prefs.isPaused
                          ? AppColors.of(context).warning
                          : AppColors.of(context).success,
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // User Notification Interval Selector Section (Core Motive)
          prefsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (prefs) {
              final intervalMinutes = prefs.minIntervalMinutes;
              final intervalHours = intervalMinutes ~/ 60;
              final intervalLabel = intervalHours > 0
                  ? 'Every ${intervalHours}h'
                  : 'Every ${intervalMinutes}m';

              return Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.of(context)
                      .tintedSurface(const Color(0xFFFEF3C7))
                      .withValues(alpha: 0.4),
                  borderRadius: AppSpacing.roundedMd,
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.notifications_active_rounded,
                                size: 15,
                                color: Color(0xFFD97706),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'Interval: $intervalLabel',
                                  style: AppTypography.of(context).labelSmall!
                                      .copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.of(
                                          context,
                                        ).foreground(const Color(0xFF92400E)),
                                        fontSize: 11,
                                      ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            context.pushNamed(RouteNames.smartRecallSetup);
                          },
                          child: Text(
                            'Edit',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.of(context).primaryAccent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildIntervalOption(
                          context,
                          label: '1h',
                          minutes: 60,
                          currentMinutes: intervalMinutes,
                          onSelected: () {
                            _updateInterval(context, ref, prefs, 60);
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildIntervalOption(
                          context,
                          label: '2h',
                          minutes: 120,
                          currentMinutes: intervalMinutes,
                          onSelected: () {
                            _updateInterval(context, ref, prefs, 120);
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildIntervalOption(
                          context,
                          label: '4h',
                          minutes: 240,
                          currentMinutes: intervalMinutes,
                          onSelected: () {
                            _updateInterval(context, ref, prefs, 240);
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildIntervalOption(
                          context,
                          label: '3x/Day',
                          minutes: 240,
                          currentMinutes: intervalMinutes,
                          onSelected: () {
                            _updateInterval(context, ref, prefs, 240);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),

          // Counts Row
          dueItemsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Text('Unable to load recall items: $err'),
            data: (dueList) {
              final dueConcepts = dueList
                  .where(
                    (e) =>
                        e.type == RecallItemType.keyConcept ||
                        e.type == RecallItemType.weakConcept,
                  )
                  .length;
              final pendingMcqs = dueList
                  .where((e) => e.type == RecallItemType.mcqChallenge)
                  .length;
              final pendingCards = dueList
                  .where((e) => e.type == RecallItemType.flashcard)
                  .length;

              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _buildItemStat(
                          context,
                          label: 'Concepts Due',
                          count: '$dueConcepts',
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _buildItemStat(
                          context,
                          label: 'Pending MCQs',
                          count: '$pendingMcqs',
                          color: const Color(0xFF8B5CF6),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _buildItemStat(
                          context,
                          label: 'Flashcards',
                          count: '$pendingCards',
                          color: const Color(0xFFF59E0B),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.alarm_on_rounded,
                            size: 16,
                            color: AppColors.of(context).textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Next: In ~30m',
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: AppColors.of(context).textTertiary,
                                  fontSize: 11,
                                ),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          context.goNamed(RouteNames.recall);
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 16),
                        label: const Text('Start Revision'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          minimumSize: const Size(0, 36),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildIntervalOption(
    BuildContext context, {
    required String label,
    required int minutes,
    required int currentMinutes,
    required VoidCallback onSelected,
  }) {
    final isSelected = currentMinutes == minutes;
    return Expanded(
      child: InkWell(
        onTap: onSelected,
        borderRadius: AppSpacing.roundedSm,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary
                : AppColors.of(context).surface,
            borderRadius: AppSpacing.roundedSm,
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : AppColors.of(context).border,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? Colors.white
                  : AppColors.of(context).textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _updateInterval(
    BuildContext context,
    WidgetRef ref,
    NotificationPreferenceModel prefs,
    int minutes,
  ) async {
    await ref
        .read(smartRecallPreferencesProvider.notifier)
        .updatePreferences(
          prefs.copyWith(minIntervalMinutes: minutes, isPaused: false),
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showFeedback(
        '⚡ Notification interval updated to every ${minutes ~/ 60} hour(s)!',
        tone: FeedbackTone.success,
        duration: const Duration(seconds: 2),
      );
    }
  }

  Widget _buildItemStat(
    BuildContext context, {
    required String label,
    required String count,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: AppSpacing.roundedMd,
      ),
      child: Column(
        children: [
          Text(
            count,
            style: AppTypography.of(context).titleLarge!.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.of(context).foreground(color),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTypography.of(context).labelSmall!.copyWith(
              color: AppColors.of(context).textSecondary,
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
