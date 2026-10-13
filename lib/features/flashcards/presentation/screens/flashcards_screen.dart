import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/flashcard_model.dart';
import '../providers/flashcards_provider.dart';
import '../widgets/flashcard_widget.dart';

class FlashcardsScreen extends ConsumerWidget {
  final String documentId;

  const FlashcardsScreen({super.key, required this.documentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionState = ref.watch(flashcardsSessionProvider(documentId));
    final notifier = ref.read(flashcardsSessionProvider(documentId).notifier);
    final docAsync = ref.watch(documentDetailsProvider(documentId));

    final docTitle = docAsync.valueOrNull?.title ?? 'Flashcards Review';

    if (sessionState.isLoading) {
      return const AppScaffold(
        body: Center(child: AppLoading(message: 'Loading study cards...')),
      );
    }

    if (sessionState.error != null) {
      return AppScaffold(
        appBar: AppBar(
          title: Text(docTitle),
          leading: const AppBackButton(fallbackRouteName: RouteNames.home),
        ),
        body: Center(child: Text(sessionState.error!)),
      );
    }

    if (sessionState.cards.isEmpty) {
      return AppScaffold(
        appBar: AppBar(
          title: Text(docTitle),
          leading: const AppBackButton(fallbackRouteName: RouteNames.home),
        ),
        body: const Center(
          child: Text('No flashcards available for this document.'),
        ),
      );
    }

    final currentCard = sessionState.cards[sessionState.currentIndex];
    final total = sessionState.totalCards;
    final currentNum = sessionState.currentIndex + 1;
    final isDone = sessionState.isSessionCompleted;

    return AppScaffold(
      appBar: AppBar(
        title: Text(docTitle),
        leading: const AppBackButton(fallbackRouteName: RouteNames.home),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Restart Deck',
            onPressed: () => notifier.resetSession(),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Spaced Repetition Rating Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _FeedbackButton(
                  feedback: FlashcardReviewFeedback.again,
                  color: AppColors.error,
                  onTap: () => notifier.rateCard(FlashcardReviewFeedback.again),
                ),
                _FeedbackButton(
                  feedback: FlashcardReviewFeedback.hard,
                  color: AppColors.warning,
                  onTap: () => notifier.rateCard(FlashcardReviewFeedback.hard),
                ),
                _FeedbackButton(
                  feedback: FlashcardReviewFeedback.good,
                  color: AppColors.primary,
                  onTap: () => notifier.rateCard(FlashcardReviewFeedback.good),
                ),
                _FeedbackButton(
                  feedback: FlashcardReviewFeedback.easy,
                  color: AppColors.success,
                  onTap: () => notifier.rateCard(FlashcardReviewFeedback.easy),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            // Navigation Controls
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Previous',
                    variant: AppButtonVariant.outline,
                    icon: Icons.chevron_left_rounded,
                    onPressed: sessionState.currentIndex > 0
                        ? () => notifier.previousCard()
                        : null,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppButton(
                    label: 'Flip Card',
                    icon: Icons.flip_rounded,
                    onPressed: () => notifier.flipCard(),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppButton(
                    label: 'Next',
                    variant: AppButtonVariant.outline,
                    icon: Icons.chevron_right_rounded,
                    onPressed: sessionState.currentIndex < total - 1
                        ? () => notifier.nextCard()
                        : null,
                  ),
                ),
              ],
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
                // Session Progress Bar & Counter
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Card $currentNum of $total',
                      style: AppTypography.titleSmall.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${sessionState.reviewedCount}/$total Reviewed',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total > 0
                        ? (sessionState.reviewedCount / total)
                        : 0.0,
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Interactive 3D Flip Card
                FlashcardWidget(
                  card: currentCard,
                  isFlipped: sessionState.isFlipped,
                  onFlip: () => notifier.flipCard(),
                  onToggleBookmark: () =>
                      notifier.toggleBookmark(currentCard.id),
                ),

                const SizedBox(height: AppSpacing.xl),

                // Spaced Repetition Status Info
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'Current repetition: ${currentCard.repetitionCount} • Interval: ${currentCard.intervalDays} day${currentCard.intervalDays == 1 ? '' : 's'}',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (isDone) ...[
                  const SizedBox(height: AppSpacing.xl),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: AppSpacing.roundedMd,
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.celebration_rounded,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'All cards in this deck have been reviewed for today!',
                            style: AppTypography.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackButton extends StatelessWidget {
  final FlashcardReviewFeedback feedback;
  final Color color;
  final VoidCallback onTap;

  const _FeedbackButton({
    required this.feedback,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.roundedSm,
      child: Container(
        width: 72,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: AppSpacing.roundedSm,
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              feedback.label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '+${feedback.baseDays}d',
              style: TextStyle(
                color: color.withValues(alpha: 0.8),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
