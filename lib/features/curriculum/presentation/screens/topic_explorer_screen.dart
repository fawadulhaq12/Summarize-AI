import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/topic_model.dart';
import '../providers/curriculum_provider.dart';

class TopicExplorerScreen extends ConsumerWidget {
  final String chapterId;

  const TopicExplorerScreen({super.key, required this.chapterId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chapterAsync = ref.watch(currentChapterProvider(chapterId));
    final topicsAsync = ref.watch(topicsForChapterProvider(chapterId));
    final recallStates = ref.watch(topicSmartRecallNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      appBar: AppTransparentAppBar(
        title: chapterAsync.when(
          loading: () => 'Topics',
          error: (_, __) => 'Topics',
          data: (chap) => chap?.title ?? 'Chapter Topics',
        ),
        fallbackRouteName: RouteNames.subjects,
      ),
      body: topicsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Error loading topics: $err',
            style: AppTypography.of(
              context,
            ).bodyMedium!.copyWith(color: AppColors.of(context).error),
          ),
        ),
        data: (topics) {
          if (topics.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.topic_rounded,
                      size: 48,
                      color: AppColors.of(
                        context,
                      ).textTertiary.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'No Topics Available',
                      style: AppTypography.of(
                        context,
                      ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'No individual topics were parsed for this chapter yet.',
                      textAlign: TextAlign.center,
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: topics.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) {
              final topic = topics[index];
              final isInRecall =
                  recallStates[topic.id] ?? topic.isInSmartRecall;

              return _TopicCard(
                topic: topic,
                isInSmartRecall: isInRecall,
                onToggleRecall: () async {
                  try {
                    await ref
                        .read(topicSmartRecallNotifierProvider.notifier)
                        .toggleRecall(topic.id, isInRecall);
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showFeedback(
                        'Could not update recall. Please try again.',
                        tone: FeedbackTone.error,
                      );
                    }
                    return;
                  }
                  if (context.mounted) {
                    final statusMsg = !isInRecall
                        ? 'Added "${topic.title}" to Smart Recall'
                        : 'Removed "${topic.title}" from Smart Recall';
                    ScaffoldMessenger.of(
                      context,
                    ).showFeedback(statusMsg, tone: FeedbackTone.success);
                  }
                },
                onReadSummary: () => _showSummaryModal(context, topic),
                onPracticeMcq: () {
                  context.pushNamed(
                    RouteNames.mcqGenerator,
                    pathParameters: {'id': topic.documentId},
                  );
                },
                onPracticeFlashcards: () {
                  context.pushNamed(
                    RouteNames.flashcards,
                    pathParameters: {'id': topic.documentId},
                  );
                },
                onAskAi: () => _showAskAiDialog(context, topic),
              );
            },
          );
        },
      ),
    );
  }

  void _showSummaryModal(BuildContext context, TopicModel topic) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.75,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.of(context).border,
                    borderRadius: AppSpacing.roundedFull,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                topic.title,
                style: AppTypography.of(
                  context,
                ).titleLarge!.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: AppSpacing.md),

              // Simple Explanation Section
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.of(context).primaryLight,
                  borderRadius: AppSpacing.roundedMd,
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          color: AppColors.of(context).primaryAccent,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Simple Explanation (Plain English)',
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            color: AppColors.of(context).primaryAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      topic.simpleExplanation,
                      style: AppTypography.of(context).bodyMedium!.copyWith(
                        color: AppColors.of(context).textPrimary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Detailed Summary
              Text(
                'Detailed Topic Summary',
                style: AppTypography.of(
                  context,
                ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                topic.summary,
                style: AppTypography.of(context).bodyMedium!.copyWith(
                  color: AppColors.of(context).textSecondary,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Key Concepts
              if (topic.keyConcepts.isNotEmpty) ...[
                Text(
                  'Key Extracted Concepts',
                  style: AppTypography.of(
                    context,
                  ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ...topic.keyConcepts.map(
                  (concept) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: AppColors.of(context).success,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            concept,
                            style: AppTypography.of(
                              context,
                            ).bodyMedium!.copyWith(fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showAskAiDialog(BuildContext context, TopicModel topic) {
    final promptCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              color: AppColors.of(context).primaryAccent,
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(
              'Ask AI About Topic',
              style: AppTypography.of(
                context,
              ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Topic: ${topic.title}',
              style: AppTypography.of(context).labelSmall!.copyWith(
                color: AppColors.of(context).textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: promptCtrl,
              decoration: const InputDecoration(
                hintText:
                    'e.g. Can you explain this with a real clinical example?',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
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
              final query = promptCtrl.text.trim();
              Navigator.of(dialogCtx).pop();
              if (query.isNotEmpty) {
                ScaffoldMessenger.of(
                  context,
                ).showFeedback('AI Assistant queried for "${topic.title}"');
              }
            },
            child: const Text('Ask Question'),
          ),
        ],
      ),
    );
  }
}

class _TopicCard extends StatelessWidget {
  final TopicModel topic;
  final bool isInSmartRecall;
  final VoidCallback onToggleRecall;
  final VoidCallback onReadSummary;
  final VoidCallback onPracticeMcq;
  final VoidCallback onPracticeFlashcards;
  final VoidCallback onAskAi;

  const _TopicCard({
    required this.topic,
    required this.isInSmartRecall,
    required this.onToggleRecall,
    required this.onReadSummary,
    required this.onPracticeMcq,
    required this.onPracticeFlashcards,
    required this.onAskAi,
  });

  @override
  Widget build(BuildContext context) {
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
          // Header row with title & Smart Recall toggle
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      topic.title,
                      style: AppTypography.of(
                        context,
                      ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      topic.simpleExplanation,
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: isInSmartRecall
                    ? 'In Smart Recall'
                    : 'Add to Smart Recall',
                icon: Icon(
                  isInSmartRecall
                      ? Icons.psychology_rounded
                      : Icons.psychology_outlined,
                  color: isInSmartRecall
                      ? AppColors.of(context).primaryAccent
                      : AppColors.of(context).textTertiary,
                  size: 26,
                ),
                onPressed: onToggleRecall,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Concepts chips
          if (topic.keyConcepts.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: topic.keyConcepts.take(2).map((c) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.of(context).surfaceSubtle,
                    borderRadius: AppSpacing.roundedSm,
                  ),
                  child: Text(
                    c,
                    style: AppTypography.of(context).labelSmall!.copyWith(
                      color: AppColors.of(context).textSecondary,
                      fontSize: 11,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          // Action Toolbar
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onReadSummary,
                icon: const Icon(Icons.menu_book_rounded, size: 16),
                label: const Text('Read Summary'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.of(context).primaryAccent,
                  side: BorderSide(color: AppColors.of(context).border),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  textStyle: AppTypography.of(
                    context,
                  ).labelSmall!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onPracticeMcq,
                icon: const LearningCategoryIcon(
                  LearningCategory.quiz,
                  size: 24,
                ),
                label: const Text('Practice MCQs'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.of(context).primaryAccent,
                  side: BorderSide(color: AppColors.of(context).border),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  textStyle: AppTypography.of(
                    context,
                  ).labelSmall!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onPracticeFlashcards,
                icon: const LearningCategoryIcon(
                  LearningCategory.flashcards,
                  size: 24,
                ),
                label: const Text('Flashcards'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.of(context).primaryAccent,
                  side: BorderSide(color: AppColors.of(context).border),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  textStyle: AppTypography.of(
                    context,
                  ).labelSmall!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'Ask AI',
                icon: Icon(
                  Icons.auto_awesome_rounded,
                  size: 20,
                  color: AppColors.of(context).info,
                ),
                onPressed: onAskAi,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
