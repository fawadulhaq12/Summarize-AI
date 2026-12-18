import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/chapter_model.dart';
import '../providers/curriculum_provider.dart';

class ChapterExplorerScreen extends ConsumerWidget {
  final String documentId;

  const ChapterExplorerScreen({super.key, required this.documentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chaptersAsync = ref.watch(chaptersForDocumentProvider(documentId));
    final docAsync = ref.watch(documentDetailsProvider(documentId));

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      appBar: AppTransparentAppBar(
        title: 'Chapter Explorer',
        fallbackRouteName: RouteNames.subjects,
        actions: [
          IconButton(
            tooltip: 'Book Details',
            icon: Icon(
              Icons.info_outline_rounded,
              color: AppColors.of(context).textPrimary,
            ),
            onPressed: () {
              context.pushNamed(
                RouteNames.documentDetails,
                pathParameters: {'id': documentId},
              );
            },
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Book Header banner
          Container(
            width: double.infinity,
            color: AppColors.of(context).surface,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: docAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
              data: (doc) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.of(context).primaryLight,
                          borderRadius: AppSpacing.roundedSm,
                        ),
                        child: Icon(
                          Icons.menu_book_rounded,
                          color: AppColors.of(context).primaryAccent,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc?.title ?? 'Textbook Chapters',
                              style: AppTypography.of(context).titleMedium!
                                  .copyWith(fontWeight: FontWeight.w700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${doc?.pageCount ?? 0} Pages • ${doc?.formattedSize ?? "Uploaded"}',
                              style: AppTypography.of(context).bodySmall!
                                  .copyWith(
                                    color: AppColors.of(context).textSecondary,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // AI Extraction Note Banner
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.of(context).info.withValues(alpha: 0.08),
                      borderRadius: AppSpacing.roundedSm,
                      border: Border.all(
                        color: AppColors.of(
                          context,
                        ).info.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome_rounded,
                          size: 16,
                          color: AppColors.of(context).info,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'AI-generated chapter boundaries are proposed learning divisions from your document.',
                            style: AppTypography.of(context).labelSmall!
                                .copyWith(color: AppColors.of(context).info),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: AppColors.of(context).border),

          // Chapter List
          Expanded(
            child: chaptersAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Error loading chapters: $err',
                  style: AppTypography.of(
                    context,
                  ).bodyMedium!.copyWith(color: AppColors.of(context).error),
                ),
              ),
              data: (chapters) {
                if (chapters.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.format_list_bulleted_rounded,
                            size: 48,
                            color: AppColors.of(
                              context,
                            ).textTertiary.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'No Chapters Detected',
                            style: AppTypography.of(context).titleMedium!
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'The AI is analyzing this book to partition it into structured study chapters.',
                            textAlign: TextAlign.center,
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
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
                  itemCount: chapters.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final chapter = chapters[index];
                    return _ChapterCard(
                      chapter: chapter,
                      onOpen: () {
                        context.pushNamed(
                          RouteNames.topics,
                          pathParameters: {'chapterId': chapter.id},
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterCard extends StatelessWidget {
  final ChapterModel chapter;
  final VoidCallback onOpen;

  const _ChapterCard({required this.chapter, required this.onOpen});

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.of(context).primaryLight,
                  borderRadius: AppSpacing.roundedSm,
                ),
                alignment: Alignment.center,
                child: Text(
                  '${chapter.chapterNumber}',
                  style: AppTypography.of(context).titleMedium!.copyWith(
                    color: AppColors.of(context).primaryAccent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chapter.title,
                      style: AppTypography.of(
                        context,
                      ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (chapter.pageRange != null) ...[
                          Icon(
                            Icons.bookmark_outline_rounded,
                            size: 14,
                            color: AppColors.of(context).textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            chapter.pageRange!,
                            style: AppTypography.of(context).labelSmall!
                                .copyWith(
                                  color: AppColors.of(context).textSecondary,
                                ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Icon(
                          Icons.topic_outlined,
                          size: 14,
                          color: AppColors.of(context).textTertiary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${chapter.topicCount} Topics',
                          style: AppTypography.of(context).labelSmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Progress indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Chapter Mastery',
                style: AppTypography.of(context).labelSmall!.copyWith(
                  color: AppColors.of(context).textSecondary,
                ),
              ),
              Text(
                '${chapter.progressPercentage}%',
                style: AppTypography.of(context).labelSmall!.copyWith(
                  color: AppColors.of(context).primaryAccent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: AppSpacing.roundedFull,
            child: LinearProgressIndicator(
              value: chapter.progressPercentage / 100.0,
              backgroundColor: AppColors.of(context).surfaceSubtle,
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Open chapter action
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.explore_rounded, size: 16),
              label: const Text('Explore Topics'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                textStyle: AppTypography.of(
                  context,
                ).labelMedium!.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
