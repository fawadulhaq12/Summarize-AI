import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../concepts/presentation/providers/concepts_provider.dart';
import '../../../documents/domain/models/document_model.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../providers/quiz_provider.dart';

class McqGeneratorScreen extends ConsumerWidget {
  final String documentId;

  const McqGeneratorScreen({super.key, required this.documentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docAsync = ref.watch(documentDetailsProvider(documentId));
    final conceptsAsync = ref.watch(conceptsForDocumentProvider(documentId));
    final generatorState = ref.watch(quizGeneratorNotifierProvider);
    final notifier = ref.read(quizGeneratorNotifierProvider.notifier);

    return AppScaffold(
      appBar: AppBar(
        title: const Text('MCQ Generator'),
        leading: const AppBackButton(fallbackRouteName: RouteNames.home),
      ),
      body: docAsync.when(
        loading: () =>
            const Center(child: AppLoading(message: 'Loading document...')),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (doc) {
          final document =
              doc ??
              DocumentModel(
                id: documentId,
                title: 'Machine Learning Foundations.pdf',
                type: DocumentType.pdf,
                sizeBytes: 2450000,
                createdAt: DateTime.now(),
                pageCount: 12,
              );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Document Header Card
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: document.type.backgroundColor,
                              borderRadius: AppSpacing.roundedSm,
                            ),
                            child: Icon(
                              document.type.icon,
                              color: document.type.color,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  document.title,
                                  style: AppTypography.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${document.type.label} • ${document.formattedSize} • ${document.pageCount ?? 1} pages',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Number of Questions
                    Text(
                      'Number of Questions',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Choose how many practice questions to generate for this session.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [5, 10, 20, 50].map((count) {
                        final isSelected =
                            generatorState.questionCount == count;
                        return ChoiceChip(
                          label: Text('$count Questions'),
                          selected: isSelected,
                          onSelected: (_) => notifier.setQuestionCount(count),
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Difficulty Level
                    Text(
                      'Difficulty Level',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Target challenge level based on question complexity and depth.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: ['Easy', 'Medium', 'Hard', 'Mixed'].map((diff) {
                        final isSelected = generatorState.difficulty == diff;
                        return ChoiceChip(
                          label: Text(diff),
                          selected: isSelected,
                          onSelected: (_) => notifier.setDifficulty(diff),
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Question Types
                    Text(
                      'Question Type',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppSpacing.roundedSm,
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Single-Answer Multiple Choice (4 Options)',
                                  style: AppTypography.titleSmall.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  'Standard competitive exam format with one verified correct answer.',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.textTertiary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Specific Concepts Focus
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Concept Focus',
                            style: AppTypography.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => notifier.selectAllConcepts(),
                          child: Text(
                            generatorState.selectedConcepts.isEmpty
                                ? 'All Selected'
                                : 'Select All',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Optionally select specific key concepts extracted from this document.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    conceptsAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => const SizedBox.shrink(),
                      data: (concepts) {
                        if (concepts.isEmpty) {
                          return const Text(
                            'No concepts found for this document.',
                          );
                        }
                        return Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: concepts.map((concept) {
                            final isSelected = generatorState.selectedConcepts
                                .contains(concept.title);
                            return FilterChip(
                              label: Text(concept.title),
                              selected: isSelected,
                              onSelected: (_) =>
                                  notifier.toggleConcept(concept.title),
                              selectedColor: AppColors.primaryLight,
                              checkmarkColor: AppColors.primaryDark,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? AppColors.primaryDark
                                    : AppColors.textPrimary,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),

                    const SizedBox(height: AppSpacing.xxl),

                    // Error banner
                    if (generatorState.errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: AppSpacing.roundedSm,
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          generatorState.errorMessage!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    // Generate Button
                    AppButton(
                      label: generatorState.isGenerating
                          ? 'Generating Practice Session...'
                          : 'Generate Practice Session',
                      icon: Icons.auto_awesome_rounded,
                      isLoading: generatorState.isGenerating,
                      onPressed: generatorState.isGenerating
                          ? null
                          : () async {
                              final session = await notifier.generateSession(
                                documentId: document.id,
                                documentTitle: document.title,
                              );
                              if (session != null && context.mounted) {
                                context.pushNamed(
                                  RouteNames.mcqPractice,
                                  pathParameters: {'sessionId': session.id},
                                );
                              }
                            },
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
