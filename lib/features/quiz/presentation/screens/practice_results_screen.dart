import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../providers/quiz_provider.dart';

class PracticeResultsScreen extends ConsumerWidget {
  final String sessionId;

  const PracticeResultsScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(quizPracticeNotifierProvider(sessionId));
    final notifier = ref.read(quizPracticeNotifierProvider(sessionId).notifier);

    return sessionAsync.when(
      loading: () => const AppScaffold(
        body: Center(child: AppLoading(message: 'Calculating results...')),
      ),
      error: (err, _) => AppScaffold(
        appBar: const AppTransparentAppBar(
          title: 'Practice Results',
          fallbackRouteName: RouteNames.study,
        ),
        body: Center(child: Text('Error: $err')),
      ),
      data: (session) {
        final total = session.totalQuestions;
        final correct = session.correctAnswersCount;
        final incorrect = session.incorrectAnswersCount;
        final skipped = session.skippedQuestionsCount;
        final accuracy = session.accuracyPercentage;
        final conceptScores = session.conceptPerformance;

        // Check if accuracy is high
        final isPassed = accuracy >= 70.0;

        return AppScaffold(
          appBar: const AppTransparentAppBar(
            title: 'Practice Results',
            fallbackRouteName: RouteNames.study,
          ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.of(context).surface,
              border: Border(
                top: BorderSide(color: AppColors.of(context).border),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Retry Quiz',
                    variant: AppButtonVariant.outline,
                    icon: Icons.refresh_rounded,
                    onPressed: () async {
                      await notifier.retry();
                      if (context.mounted) {
                        context.pushReplacementNamed(
                          RouteNames.mcqPractice,
                          pathParameters: {'sessionId': session.id},
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppButton(
                    label: 'Done',
                    icon: Icons.check_rounded,
                    onPressed: () => context.goNamed(RouteNames.study),
                  ),
                ),
              ],
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Score Hero Banner
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        children: [
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isPassed
                                  ? AppColors.of(
                                      context,
                                    ).success.withValues(alpha: 0.12)
                                  : AppColors.of(
                                      context,
                                    ).warning.withValues(alpha: 0.12),
                            ),
                            child: Icon(
                              isPassed
                                  ? Icons.emoji_events_rounded
                                  : Icons.trending_up_rounded,
                              size: 44,
                              color: isPassed
                                  ? AppColors.of(context).success
                                  : AppColors.of(context).warning,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            '${accuracy.toStringAsFixed(1)}% Accuracy',
                            style: AppTypography.of(context).headlineMedium!
                                .copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isPassed
                                      ? AppColors.of(context).success
                                      : AppColors.of(context).warning,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isPassed
                                ? 'Outstanding mastery on this topic!'
                                : 'Good practice! Review incorrect concepts to reinforce retention.',
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: AppColors.of(context).textSecondary,
                                ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            session.documentTitle,
                            style: AppTypography.of(context).titleSmall!
                                .copyWith(
                                  color: AppColors.of(context).primaryAccent,
                                  fontWeight: FontWeight.w600,
                                ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Metrics Grid (Total, Correct, Incorrect, Skipped, Time Spent)
                    Text(
                      'Session Performance Metrics',
                      style: AppTypography.of(
                        context,
                      ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: AppSpacing.md,
                      childAspectRatio: 2.2,
                      children: [
                        _StatTile(
                          label: 'Total Questions',
                          value: '$total',
                          icon: Icons.format_list_numbered_rounded,
                          color: AppColors.primary,
                        ),
                        _StatTile(
                          label: 'Correct Answers',
                          value: '$correct',
                          icon: Icons.check_circle_outline_rounded,
                          color: AppColors.of(context).success,
                        ),
                        _StatTile(
                          label: 'Incorrect Answers',
                          value: '$incorrect',
                          icon: Icons.highlight_off_rounded,
                          color: AppColors.of(context).error,
                        ),
                        _StatTile(
                          label: 'Skipped Questions',
                          value: '$skipped',
                          icon: Icons.redo_rounded,
                          color: AppColors.of(context).textTertiary,
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.of(context).surface,
                        borderRadius: AppSpacing.roundedSm,
                        border: Border.all(color: AppColors.of(context).border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            color: AppColors.of(context).primaryAccent,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            'Total Time Spent:',
                            style: AppTypography.of(
                              context,
                            ).bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const Spacer(),
                          Text(
                            session.formattedTimeSpent,
                            style: AppTypography.of(context).titleSmall!
                                .copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.of(context).primaryAccent,
                                ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Performance by Concept Breakdown
                    Text(
                      'Performance by Concept',
                      style: AppTypography.of(
                        context,
                      ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ...conceptScores.values.map((cs) {
                      final pct = cs.percentage;
                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).surface,
                          borderRadius: AppSpacing.roundedMd,
                          border: Border.all(
                            color: AppColors.of(context).border,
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
                                    cs.conceptTitle,
                                    style: AppTypography.of(
                                      context,
                                    ).titleSmall!.copyWith(fontSize: 14),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${cs.correct}/${cs.total} (${pct.toStringAsFixed(0)}%)',
                                  style: AppTypography.of(context).labelLarge!
                                      .copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: pct >= 70
                                            ? AppColors.of(context).success
                                            : AppColors.of(context).warning,
                                      ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: cs.total > 0
                                    ? cs.correct / cs.total
                                    : 0.0,
                                minHeight: 6,
                                backgroundColor: AppColors.of(context).border,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  pct >= 70
                                      ? AppColors.of(context).success
                                      : AppColors.of(context).warning,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),

                    if (conceptScores.values.any(
                      (cs) => cs.percentage < 70,
                    )) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.of(
                            context,
                          ).warningLight.withValues(alpha: 0.3),
                          borderRadius: AppSpacing.roundedMd,
                          border: Border.all(
                            color: AppColors.of(
                              context,
                            ).warning.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.psychology_rounded,
                                  color: AppColors.of(context).primaryAccent,
                                  size: 22,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Weak Concepts Flagged for Review',
                                    style: AppTypography.of(context).titleSmall!
                                        .copyWith(
                                          color: AppColors.of(
                                            context,
                                          ).textPrimary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Reinforce these concepts with automated SM-2 spaced repetition reminders.',
                              style: AppTypography.of(context).bodySmall!
                                  .copyWith(
                                    color: AppColors.of(context).textSecondary,
                                  ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () {
                                context.pushNamed(RouteNames.smartRecallSetup);
                              },
                              icon: const Icon(
                                Icons.alarm_add_rounded,
                                size: 16,
                              ),
                              label: const Text(
                                'Configure Smart Recall for Weak Concepts',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                textStyle: AppTypography.of(context).labelSmall!
                                    .copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.xl),

                    // Review Incorrect Answers Button
                    if (incorrect > 0) ...[
                      AppButton(
                        label: 'Review Incorrect Answers ($incorrect)',
                        icon: Icons.find_in_page_outlined,
                        variant: AppButtonVariant.outline,
                        onPressed: () {
                          // Find first incorrect question index
                          for (int i = 0; i < session.questions.length; i++) {
                            final ans = session.userAnswers[i];
                            if (ans != null &&
                                !session.questions[i].isCorrect(ans)) {
                              context.pushNamed(
                                RouteNames.answerExplanation,
                                pathParameters: {'sessionId': session.id},
                                queryParameters: {
                                  'questionIndex': i.toString(),
                                },
                              );
                              break;
                            }
                          }
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: AppColors.of(context).border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: AppSpacing.roundedSm,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: AppTypography.of(
                    context,
                  ).titleMedium!.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  label,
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
        ],
      ),
    );
  }
}
