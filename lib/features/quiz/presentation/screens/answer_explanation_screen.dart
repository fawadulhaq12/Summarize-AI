import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../providers/quiz_provider.dart';

class AnswerExplanationScreen extends ConsumerWidget {
  final String sessionId;
  final int questionIndex;

  const AnswerExplanationScreen({
    super.key,
    required this.sessionId,
    required this.questionIndex,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(quizPracticeNotifierProvider(sessionId));
    final notifier = ref.read(quizPracticeNotifierProvider(sessionId).notifier);

    return sessionAsync.when(
      loading: () => const AppScaffold(
        body: Center(child: AppLoading(message: 'Loading explanation...')),
      ),
      error: (err, _) => AppScaffold(
        appBar: AppBar(
          title: const Text('Explanation'),
          leading: const AppBackButton(fallbackRouteName: RouteNames.home),
        ),
        body: Center(child: Text('Error: $err')),
      ),
      data: (session) {
        if (questionIndex < 0 || questionIndex >= session.questions.length) {
          return const AppScaffold(
            body: Center(child: Text('Question not found')),
          );
        }

        final question = session.questions[questionIndex];
        final selectedIndex = session.userAnswers[questionIndex];
        final isAnswered = selectedIndex != null;
        final isCorrect = isAnswered && question.isCorrect(selectedIndex);
        final hasNextQuestion = questionIndex < session.totalQuestions - 1;

        return AppScaffold(
          appBar: AppBar(
            title: Text('Explanation • Q${questionIndex + 1}'),
            leading: const AppBackButton(fallbackRouteName: RouteNames.home),
          ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Back to Practice',
                    variant: AppButtonVariant.outline,
                    onPressed: () => context.pop(),
                  ),
                ),
                if (hasNextQuestion) ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: AppButton(
                      label: 'Next Question',
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () {
                        notifier.goToQuestion(questionIndex + 1);
                        context.pop();
                      },
                    ),
                  ),
                ],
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
                    // Status Badge (Correct / Incorrect / Unanswered)
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: !isAnswered
                            ? AppColors.textTertiary.withValues(alpha: 0.1)
                            : (isCorrect
                                  ? AppColors.success.withValues(alpha: 0.1)
                                  : AppColors.error.withValues(alpha: 0.1)),
                        borderRadius: AppSpacing.roundedMd,
                        border: Border.all(
                          color: !isAnswered
                              ? AppColors.border
                              : (isCorrect
                                    ? AppColors.success.withValues(alpha: 0.3)
                                    : AppColors.error.withValues(alpha: 0.3)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            !isAnswered
                                ? Icons.help_outline_rounded
                                : (isCorrect
                                      ? Icons.check_circle_rounded
                                      : Icons.cancel_rounded),
                            color: !isAnswered
                                ? AppColors.textSecondary
                                : (isCorrect
                                      ? AppColors.success
                                      : AppColors.error),
                            size: 28,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  !isAnswered
                                      ? 'Question Unanswered'
                                      : (isCorrect
                                            ? 'Correct Answer!'
                                            : 'Incorrect Answer'),
                                  style: AppTypography.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: !isAnswered
                                        ? AppColors.textSecondary
                                        : (isCorrect
                                              ? AppColors.success
                                              : AppColors.error),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  !isAnswered
                                      ? 'You have not submitted an option for this question yet.'
                                      : (isCorrect
                                            ? 'Great job! Your selected option is verified.'
                                            : 'Review the breakdown below to understand the correct concept.'),
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // Question Card
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: AppSpacing.roundedSm,
                                ),
                                child: Text(
                                  question.conceptTitle,
                                  style: AppTypography.labelSmall.copyWith(
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'Difficulty: ${question.difficulty.label}',
                                style: AppTypography.labelSmall.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            question.text,
                            style: AppTypography.titleMedium.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // Answer Options Breakdown
                    Text(
                      'Options Breakdown',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    ...List.generate(question.options.length, (optIdx) {
                      final optionText = question.options[optIdx];
                      final isUserSelection = selectedIndex == optIdx;
                      final isOptionCorrect =
                          question.correctAnswerIndex == optIdx;

                      Color bg = AppColors.surface;
                      Color border = AppColors.border;
                      Color textColor = AppColors.textPrimary;
                      Widget? badge;

                      if (isOptionCorrect) {
                        bg = AppColors.success.withValues(alpha: 0.08);
                        border = AppColors.success;
                        badge = Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.success,
                            borderRadius: AppSpacing.roundedSm,
                          ),
                          child: const Text(
                            'CORRECT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        );
                      } else if (isUserSelection && !isOptionCorrect) {
                        bg = AppColors.error.withValues(alpha: 0.08);
                        border = AppColors.error;
                        badge = Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.error,
                            borderRadius: AppSpacing.roundedSm,
                          ),
                          child: const Text(
                            'YOUR ANSWER',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        );
                      }

                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: AppSpacing.roundedMd,
                          border: Border.all(
                            color: border,
                            width: (isOptionCorrect || isUserSelection)
                                ? 1.5
                                : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isOptionCorrect
                                    ? AppColors.success
                                    : (isUserSelection
                                          ? AppColors.error
                                          : AppColors.border),
                              ),
                              child: Center(
                                child: Text(
                                  String.fromCharCode(65 + optIdx),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Text(
                                optionText,
                                style: AppTypography.bodyMedium.copyWith(
                                  fontWeight:
                                      (isOptionCorrect || isUserSelection)
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: textColor,
                                ),
                              ),
                            ),
                            if (badge != null) badge,
                          ],
                        ),
                      );
                    }),

                    const SizedBox(height: AppSpacing.lg),

                    // Explanation Card
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Icon(
                                Icons.menu_book_rounded,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              SizedBox(width: AppSpacing.sm),
                              Text(
                                'Concept Explanation',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            question.explanation,
                            style: AppTypography.bodyMedium.copyWith(
                              height: 1.5,
                            ),
                          ),
                          if (question.sourcePageReference != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: AppSpacing.roundedSm,
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.bookmark_added_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Source Reference: ${question.sourcePageReference}',
                                    style: AppTypography.bodySmall.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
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
