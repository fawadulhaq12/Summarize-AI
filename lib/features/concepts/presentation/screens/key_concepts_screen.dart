import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/concept_model.dart';
import '../providers/concepts_provider.dart';

class KeyConceptsScreen extends ConsumerStatefulWidget {
  final String documentId;

  const KeyConceptsScreen({super.key, required this.documentId});

  @override
  ConsumerState<KeyConceptsScreen> createState() => _KeyConceptsScreenState();
}

class _KeyConceptsScreenState extends ConsumerState<KeyConceptsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final docAsync = ref.watch(documentDetailsProvider(widget.documentId));
    final conceptsAsync = ref.watch(
      conceptsForDocumentProvider(widget.documentId),
    );
    final filteredConcepts = ref.watch(
      filteredConceptsProvider(widget.documentId),
    );
    final currentImportanceFilter = ref.watch(conceptsImportanceFilterProvider);
    final expandedIds = ref.watch(expandedConceptIdsProvider);

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Key Concepts',
        fallbackRouteName: RouteNames.documents,
        actions: [
          IconButton(
            tooltip: 'Expand All',
            icon: const Icon(Icons.unfold_more_rounded),
            onPressed: () {
              final concepts = conceptsAsync.value ?? [];
              ref.read(expandedConceptIdsProvider.notifier).state = concepts
                  .map((c) => c.id)
                  .toSet();
            },
          ),
          IconButton(
            tooltip: 'Collapse All',
            icon: const Icon(Icons.unfold_less_rounded),
            onPressed: () {
              ref.read(expandedConceptIdsProvider.notifier).state = {};
            },
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              // Header & Search Box
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Document Context Bar
                    if (docAsync.value != null)
                      AppCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.psychology_rounded,
                              color: AppColors.of(context).primaryAccent,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                docAsync.value!.title,
                                style: AppTypography.of(context).titleSmall!
                                    .copyWith(fontWeight: FontWeight.w600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${filteredConcepts.length} Concepts Found',
                              style: AppTypography.of(context).bodySmall!
                                  .copyWith(
                                    color: AppColors.of(context).primaryAccent,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ),

                    const SizedBox(height: AppSpacing.md),

                    // Search Field
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.of(context).surface,
                        borderRadius: AppSpacing.roundedMd,
                        border: Border.all(color: AppColors.of(context).border),
                        boxShadow: AppSpacing.subtleShadow,
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) {
                          ref.read(conceptsSearchQueryProvider.notifier).state =
                              val;
                        },
                        decoration: InputDecoration(
                          hintText: 'Search extracted concepts or keywords...',
                          hintStyle: AppTypography.of(context).bodyMedium!
                              .copyWith(
                                color: AppColors.of(context).textTertiary,
                              ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: AppColors.of(context).textSecondary,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.clear_rounded,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                            .read(
                                              conceptsSearchQueryProvider
                                                  .notifier,
                                            )
                                            .state =
                                        '';
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),

                    // Filter Chips Row
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFilterChip(
                            label: 'All Priorities',
                            isSelected: currentImportanceFilter == null,
                            onSelected: () {
                              ref
                                      .read(
                                        conceptsImportanceFilterProvider
                                            .notifier,
                                      )
                                      .state =
                                  null;
                            },
                          ),
                          ...ConceptImportance.values.map(
                            (imp) => _buildFilterChip(
                              label: imp.label,
                              isSelected: currentImportanceFilter == imp,
                              onSelected: () {
                                ref
                                        .read(
                                          conceptsImportanceFilterProvider
                                              .notifier,
                                        )
                                        .state =
                                    imp;
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Divider(height: 1, color: AppColors.of(context).border),

              // Concepts List
              Expanded(
                child: conceptsAsync.when(
                  loading: () => const Center(
                    child: AppLoading(message: 'Extracting key concepts...'),
                  ),
                  error: (err, _) => AppErrorView(
                    message: 'Error extracting concepts: $err',
                    onRetry: () => ref.invalidate(
                      conceptsForDocumentProvider(widget.documentId),
                    ),
                  ),
                  data: (allConcepts) {
                    if (allConcepts.isEmpty) {
                      return const AppEmptyState(
                        icon: Icons.psychology_outlined,
                        title: 'No Concepts Extracted',
                        message:
                            'We could not identify distinct concepts in this document.',
                      );
                    }

                    if (filteredConcepts.isEmpty) {
                      return AppEmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No Matching Concepts',
                        message:
                            'Try adjusting your search query or importance filter.',
                        actionLabel: 'Clear Filters',
                        onAction: () {
                          _searchController.clear();
                          ref.read(conceptsSearchQueryProvider.notifier).state =
                              '';
                          ref
                                  .read(
                                    conceptsImportanceFilterProvider.notifier,
                                  )
                                  .state =
                              null;
                        },
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: filteredConcepts.length,
                      separatorBuilder: (_, __) =>
                          const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) {
                        final concept = filteredConcepts[index];
                        final isExpanded = expandedIds.contains(concept.id);

                        return _ConceptAccordionCard(
                          concept: concept,
                          isExpanded: isExpanded,
                          onToggle: () {
                            final current = Set<String>.from(
                              ref.read(expandedConceptIdsProvider),
                            );
                            if (current.contains(concept.id)) {
                              current.remove(concept.id);
                            } else {
                              current.add(concept.id);
                            }
                            ref
                                    .read(expandedConceptIdsProvider.notifier)
                                    .state =
                                current;
                          },
                          onCreateFlashcard: () {
                            context.pushNamed(
                              RouteNames.flashcards,
                              pathParameters: {'id': widget.documentId},
                            );
                          },
                          onGenerateMCQ: () {
                            context.pushNamed(
                              RouteNames.mcqGenerator,
                              pathParameters: {'id': widget.documentId},
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),

              // Bottom Action Bar
              Container(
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
                        label: 'Study Flashcards',
                        variant: AppButtonVariant.outline,
                        icon: LearningCategoryIcons.flashcards,
                        onPressed: () {
                          context.pushNamed(
                            RouteNames.flashcards,
                            pathParameters: {'id': widget.documentId},
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: AppButton(
                        label: 'Generate MCQs',
                        icon: LearningCategoryIcons.quiz,
                        onPressed: () {
                          context.pushNamed(
                            RouteNames.mcqGenerator,
                            pathParameters: {'id': widget.documentId},
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: ChoiceChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (_) => onSelected(),
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.of(context).surface,
        labelStyle: TextStyle(
          color: isSelected
              ? Colors.white
              : AppColors.of(context).textSecondary,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
        ),
        side: BorderSide(
          color: isSelected
              ? AppColors.of(context).primaryAccent
              : AppColors.of(context).border,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppSpacing.roundedFull),
        showCheckmark: false,
      ),
    );
  }
}

class _ConceptAccordionCard extends StatelessWidget {
  final ConceptModel concept;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VoidCallback onCreateFlashcard;
  final VoidCallback onGenerateMCQ;

  const _ConceptAccordionCard({
    required this.concept,
    required this.isExpanded,
    required this.onToggle,
    required this.onCreateFlashcard,
    required this.onGenerateMCQ,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(
          color: isExpanded
              ? AppColors.primary.withValues(alpha: 0.5)
              : AppColors.of(context).border,
          width: isExpanded ? 1.5 : 1.0,
        ),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: InkWell(
        onTap: onToggle,
        borderRadius: AppSpacing.roundedMd,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Row: Title, Badges, Expand Arrow
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          concept.title,
                          style: AppTypography.of(context).titleMedium!
                              .copyWith(
                                fontWeight: FontWeight.w700,
                                color: isExpanded
                                    ? AppColors.of(context).primaryAccent
                                    : AppColors.of(context).textPrimary,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            // Importance Chip
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: concept.importance.backgroundColor,
                                borderRadius: AppSpacing.roundedFull,
                                border: Border.all(
                                  color: concept.importance.color.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: Text(
                                concept.importance.label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: concept.importance.color,
                                ),
                              ),
                            ),
                            // Page Reference
                            if (concept.sourcePage != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.of(context).background,
                                  borderRadius: AppSpacing.roundedFull,
                                  border: Border.all(
                                    color: AppColors.of(context).border,
                                  ),
                                ),
                                child: Text(
                                  'Page ${concept.sourcePage}',
                                  style: AppTypography.of(context).bodySmall!
                                      .copyWith(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.of(
                                          context,
                                        ).textSecondary,
                                      ),
                                ),
                              ),
                            // Category if any
                            if (concept.category != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.of(
                                    context,
                                  ).primaryLight.withValues(alpha: 0.4),
                                  borderRadius: AppSpacing.roundedFull,
                                ),
                                child: Text(
                                  concept.category!,
                                  style: AppTypography.of(context).bodySmall!
                                      .copyWith(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.of(
                                          context,
                                        ).primaryDarkAccent,
                                      ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.of(context).textSecondary,
                  ),
                ],
              ),

              // Animated Expansion Content
              AnimatedCrossFade(
                firstChild: const SizedBox.shrink(),
                secondChild: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpacing.md),
                    const Divider(height: 1),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Explanation & Core Meaning',
                      style: AppTypography.of(context).titleSmall!.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.of(context).textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      concept.explanation,
                      style: AppTypography.of(context).bodyMedium!.copyWith(
                        color: AppColors.of(context).textPrimary,
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          icon: const LearningCategoryIcon(LearningCategory.flashcards, size: 24),
                          label: const Text('Make Flashcard'),
                          onPressed: onCreateFlashcard,
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          icon: const LearningCategoryIcon(LearningCategory.quiz, size: 24),
                          label: const Text('Generate MCQ'),
                          onPressed: onGenerateMCQ,
                        ),
                      ],
                    ),
                  ],
                ),
                crossFadeState: isExpanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 250),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
