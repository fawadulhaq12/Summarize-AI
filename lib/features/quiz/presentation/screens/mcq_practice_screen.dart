import '../../../../core/widgets/app_feedback.dart';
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
import '../../domain/models/quiz_session_model.dart';
import '../providers/quiz_provider.dart';

class McqPracticeScreen extends ConsumerWidget {
  final String sessionId;

  const McqPracticeScreen({super.key, required this.sessionId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(quizPracticeNotifierProvider(sessionId));
    final notifier = ref.read(quizPracticeNotifierProvider(sessionId).notifier);

    return sessionAsync.when(
      loading: () => const AppScaffold(
        body: Center(child: AppLoading(message: 'Loading practice session...')),
      ),
      error: (err, _) => AppScaffold(
        appBar: const AppTransparentAppBar(
          title: 'Practice Session',
          fallbackRouteName: RouteNames.home,
        ),
        body: Center(child: Text('Error: $err')),
      ),
      data: (session) {
        if (session.questions.isEmpty) {
          return const AppScaffold(
            body: Center(
              child: Text('No questions available in this session.'),
            ),
          );
        }

        final currentQuestion = session.questions[session.currentIndex];
        final selectedOption = session.userAnswers[session.currentIndex];
        final isLastQuestion =
            session.currentIndex == session.totalQuestions - 1;

        return AppScaffold(
          appBar: AppTransparentAppBar(
            title: session.documentTitle,
            fallbackRouteName: RouteNames.home,
            actions: [
              // Optional Timer Display & Toggle
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.of(context).surface,
                      borderRadius: AppSpacing.roundedFull,
                      border: Border.all(color: AppColors.of(context).border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            notifier.isTimerActive
                                ? Icons.timer_outlined
                                : Icons.timer_off_outlined,
                            size: 16,
                            color: notifier.isTimerActive
                                ? AppColors.of(context).primaryAccent
                                : AppColors.of(context).textTertiary,
                          ),
                          onPressed: () => notifier.toggleTimer(),
                          tooltip: 'Toggle Timer',
                        ),
                        const SizedBox(width: 4),
                        Text(
                          session.formattedTimeSpent,
                          style: AppTypography.of(context).labelLarge!.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.of(context).textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.grid_view_rounded),
                tooltip: 'Question Navigator',
                onPressed: () =>
                    _showQuestionGridModal(context, session, notifier),
              ),
            ],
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
                // Previous Button
                Expanded(
                  child: AppButton(
                    label: 'Previous',
                    variant: AppButtonVariant.outline,
                    icon: Icons.chevron_left_rounded,
                    onPressed: session.currentIndex > 0
                        ? () => notifier.previousQuestion()
                        : null,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                // Skip Button
                if (!session.isSubmitted && !isLastQuestion) ...[
                  OutlinedButton(
                    onPressed: () => notifier.skipQuestion(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                    ),
                    child: const Text('Skip'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                // Next / Submit Button
                Expanded(
                  child: isLastQuestion
                      ? AppButton(
                          label: session.isSubmitted
                              ? 'View Results'
                              : 'Submit Quiz',
                          icon: session.isSubmitted
                              ? Icons.analytics_outlined
                              : Icons.check_circle_outline_rounded,
                          onPressed: () async {
                            if (!session.isSubmitted) {
                              await _confirmSubmission(
                                context,
                                session,
                                notifier,
                              );
                            } else {
                              context.pushNamed(
                                RouteNames.practiceResults,
                                pathParameters: {'sessionId': session.id},
                              );
                            }
                          },
                        )
                      : AppButton(
                          label: 'Next',
                          icon: Icons.chevron_right_rounded,
                          onPressed: () => notifier.nextQuestion(),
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
                    // Question Progress Bar & Counter
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Question ${session.currentIndex + 1} of ${session.totalQuestions}',
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            color: AppColors.of(context).primaryAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.of(context).surface,
                            borderRadius: AppSpacing.roundedSm,
                            border: Border.all(
                              color: AppColors.of(context).border,
                            ),
                          ),
                          child: Text(
                            currentQuestion.conceptTitle,
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  fontSize: 12,
                                  color: AppColors.of(context).textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value:
                            (session.currentIndex + 1) / session.totalQuestions,
                        minHeight: 6,
                        backgroundColor: AppColors.of(context).border,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.primary,
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Question Card
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        currentQuestion.text,
                        style: AppTypography.of(context).titleMedium!.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // 4 Selectable Answers
                    ...List.generate(currentQuestion.options.length, (
                      optIndex,
                    ) {
                      final optionText = currentQuestion.options[optIndex];
                      final isSelected = selectedOption == optIndex;
                      final optionLetter = String.fromCharCode(65 + optIndex);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: InkWell(
                          onTap: session.isSubmitted
                              ? null
                              : () => notifier.selectAnswer(optIndex),
                          borderRadius: AppSpacing.roundedMd,
                          child: Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.of(
                                      context,
                                    ).primaryLight.withValues(alpha: 0.35)
                                  : AppColors.of(context).surface,
                              borderRadius: AppSpacing.roundedMd,
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.of(context).border,
                                width: isSelected ? 2.0 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.of(context).background,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.of(context).border,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      optionLetter,
                                      style: TextStyle(
                                        color: isSelected
                                            ? Colors.white
                                            : AppColors.of(
                                                context,
                                              ).textSecondary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Text(
                                    optionText,
                                    style: AppTypography.of(context).bodyMedium!
                                        .copyWith(
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                          color: isSelected
                                              ? AppColors.of(
                                                  context,
                                                ).primaryDarkAccent
                                              : AppColors.of(
                                                  context,
                                                ).textPrimary,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),

                    const SizedBox(height: AppSpacing.md),

                    // If question is already answered and user wants explanation
                    if (session.isSubmitted || selectedOption != null) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () {
                            context.pushNamed(
                              RouteNames.answerExplanation,
                              pathParameters: {'sessionId': session.id},
                              queryParameters: {
                                'questionIndex': session.currentIndex
                                    .toString(),
                              },
                            );
                          },
                          icon: const Icon(
                            Icons.lightbulb_outline_rounded,
                            size: 18,
                          ),
                          label: const Text('View Answer Explanation'),
                        ),
                      ),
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

  Future<void> _confirmSubmission(
    BuildContext context,
    QuizSession session,
    QuizPracticeNotifier notifier,
  ) async {
    final unanswered = session.totalQuestions - session.answeredQuestionsCount;

    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Quiz?'),
        content: Text(
          unanswered > 0
              ? 'You have $unanswered unanswered questions. Are you sure you want to finish and submit your quiz?'
              : 'You have answered all questions. Ready to view your performance analysis?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Continue Quiz'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirm Submit'),
          ),
        ],
      ),
    );

    if (shouldSubmit == true) {
      try {
        final saved = await notifier.submitQuiz();
        if (saved && context.mounted) {
          context.pushNamed(
            RouteNames.practiceResults,
            pathParameters: {'sessionId': session.id},
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showFeedback(
            'Could not save your quiz. Please try again.',
            tone: FeedbackTone.error,
          );
        }
      }
    }
  }

  void _showQuestionGridModal(
    BuildContext context,
    QuizSession session,
    QuizPracticeNotifier notifier,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Question Navigator',
                  style: AppTypography.of(
                    context,
                  ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${session.answeredQuestionsCount}/${session.totalQuestions} Answered',
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    color: AppColors.of(context).textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(session.totalQuestions, (i) {
                final isCurrent = session.currentIndex == i;
                final isAnswered = session.userAnswers[i] != null;

                Color bg = AppColors.of(context).background;
                Color border = AppColors.of(context).border;
                Color text = AppColors.of(context).textPrimary;

                if (isCurrent) {
                  border = AppColors.primary;
                  bg = AppColors.of(context).primaryLight;
                  text = AppColors.primaryDark;
                } else if (isAnswered) {
                  bg = AppColors.primary;
                  border = AppColors.primary;
                  text = Colors.white;
                }

                return InkWell(
                  onTap: () {
                    notifier.goToQuestion(i);
                    Navigator.of(ctx).pop();
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: AppSpacing.roundedSm,
                      border: Border.all(
                        color: border,
                        width: isCurrent ? 2 : 1,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: text,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }
}
