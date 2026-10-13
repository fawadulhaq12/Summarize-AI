import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../dashboard/presentation/widgets/study_activity_chart.dart';
import '../../../offline/presentation/providers/offline_sync_provider.dart';
import '../providers/analytics_provider.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(learningAnalyticsProvider);
    final syncState = ref.watch(offlineSyncNotifierProvider);

    return AppScaffold(
      appBar: AppBar(
        title: const Text('Learning Analytics'),
        leading: const AppBackButton(fallbackRouteName: RouteNames.home),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Streak & Summary Header
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: AppSpacing.roundedLg,
                boxShadow: AppSpacing.subtleShadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Text('🔥', style: TextStyle(fontSize: 28)),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${analytics.currentStreakDays}-Day Learning Streak',
                          style: AppTypography.titleMedium.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${analytics.totalStudyMinutes} mins spent learning across ${analytics.documentsUploaded} books',
                          style: AppTypography.bodySmall.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xl),

            // Dimension 1: Content Viewed
            _SectionHeader(
              title: '1. Content Viewed',
              subtitle: 'Textbooks, extracted chapters, and concepts studied',
              icon: Icons.menu_book_rounded,
              color: AppColors.primary,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.documentsUploaded}',
                    label: 'Books Uploaded',
                    icon: Icons.picture_as_pdf_rounded,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.chaptersCompleted}',
                    label: 'Chapters Explored',
                    icon: Icons.format_list_numbered_rounded,
                    color: AppColors.info,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.topicsStudied}',
                    label: 'Topics Studied',
                    icon: Icons.topic_rounded,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.xl),

            // Dimension 2: Practice Completed
            _SectionHeader(
              title: '2. Practice Completed',
              subtitle: 'Active recall trials and retrieval practice sessions',
              icon: Icons.sports_score_rounded,
              color: AppColors.warning,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.mcqsAttempted}',
                    label: 'MCQs Attempted',
                    icon: Icons.quiz_outlined,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.quizAccuracy.toStringAsFixed(1)}%',
                    label: 'Quiz Accuracy',
                    icon: Icons.check_circle_outline_rounded,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.flashcardsReviewed}',
                    label: 'Cards Flipped',
                    icon: Icons.style_outlined,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.xl),

            // Dimension 3: Concept Mastery & Recall
            _SectionHeader(
              title: '3. Concept Mastery & Smart Recall',
              subtitle:
                  'Long-term retention monitored by SM-2 spaced repetition',
              icon: Icons.psychology_rounded,
              color: AppColors.success,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.conceptsMastered}',
                    label: 'Concepts Mastered',
                    icon: Icons.verified_rounded,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.weakConceptsCount}',
                    label: 'Weak Concepts',
                    icon: Icons.priority_high_rounded,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    value: '${analytics.dueRevisionsCount}',
                    label: 'Revisions Due',
                    icon: Icons.alarm_rounded,
                    color: AppColors.warning,
                  ),
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.xl),

            // Study Activity Chart
            const StudyActivityCard(),

            const SizedBox(height: AppSpacing.xl),

            // Offline Sync Queue Status Card
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: syncState.pendingCount > 0
                          ? AppColors.warningLight
                          : AppColors.successLight,
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: Icon(
                      syncState.pendingCount > 0
                          ? Icons.cloud_queue_rounded
                          : Icons.cloud_done_rounded,
                      color: syncState.pendingCount > 0
                          ? AppColors.warning
                          : AppColors.success,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          syncState.pendingCount > 0
                              ? '${syncState.pendingCount} Offline Attempts Queued'
                              : 'All Learning Material Synced',
                          style: AppTypography.titleSmall.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          syncState.pendingCount > 0
                              ? 'Offline quiz and flashcard reviews awaiting sync'
                              : 'Local study sessions and review intervals are up to date',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (syncState.pendingCount > 0)
                    ElevatedButton(
                      onPressed: syncState.isSyncing
                          ? null
                          : () => ref
                                .read(offlineSyncNotifierProvider.notifier)
                                .syncAll(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      child: syncState.isSyncing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Sync Now'),
                    ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Text(
              title,
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const _MetricTile({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: AppColors.border),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(height: 8),
          Text(
            value,
            style: AppTypography.headlineMedium.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: AppColors.textSecondary,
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
