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
import '../../../../core/widgets/app_scaffold.dart';
import '../../../documents/domain/models/document_model.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../providers/summary_provider.dart';
import '../widgets/summary_source_header.dart';

class SummaryOptionsScreen extends ConsumerWidget {
  final String documentId;
  final SummarySource? initialSource;

  const SummaryOptionsScreen({
    super.key,
    required this.documentId,
    this.initialSource,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docAsync = ref.watch(documentDetailsProvider(documentId));
    final selectedType = ref.watch(selectedSummaryTypeProvider);
    final selectedLength = ref.watch(selectedSummaryLengthProvider);
    final selectedDifficulty = ref.watch(selectedStudyDifficultyProvider);
    final selectedScope = ref.watch(selectedSummaryScopeProvider);
    final genState = ref.watch(summaryGenerationNotifierProvider);

    // Resolve source (pasted text vs uploaded document)
    SummarySource? resolvedSource = initialSource;
    resolvedSource ??= ref.watch(currentSummarySourceProvider);
    if (resolvedSource != null && resolvedSource.id != documentId) {
      resolvedSource = null;
    }
    resolvedSource ??= ref.watch(summarySourceRegistryProvider)[documentId];

    final isPastedId = documentId.startsWith('text-');

    return AppScaffold(
      appBar: AppBar(
        title: const Text('Summary Configuration'),
        leading: const AppBackButton(fallbackRouteName: RouteNames.documents),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: Builder(
              builder: (context) {
                if (isPastedId) {
                  final source =
                      resolvedSource ??
                      SummarySource.fromPastedText(
                        id: documentId,
                        text: 'Pasted study notes',
                      );
                  return _buildConfigurationContent(
                    context: context,
                    ref: ref,
                    source: source,
                    selectedType: selectedType,
                    selectedLength: selectedLength,
                    selectedDifficulty: selectedDifficulty,
                    selectedScope: selectedScope,
                    genState: genState,
                  );
                }

                return docAsync.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (err, _) => Center(child: Text('Error: $err')),
                  data: (doc) {
                    final source =
                        resolvedSource ??
                        (doc != null
                            ? SummarySource.fromDocument(doc)
                            : SummarySource(
                                id: documentId,
                                type: SummarySourceType.document,
                                title: 'Study Document',
                                characterCount: 1800,
                                wordCount: 350,
                                documentType: DocumentType.pdf,
                                pageCount: 1,
                                formattedSize: '1.0 MB',
                                createdAt: DateTime.now(),
                              ));

                    return _buildConfigurationContent(
                      context: context,
                      ref: ref,
                      source: source,
                      selectedType: selectedType,
                      selectedLength: selectedLength,
                      selectedDifficulty: selectedDifficulty,
                      selectedScope: selectedScope,
                      genState: genState,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConfigurationContent({
    required BuildContext context,
    required WidgetRef ref,
    required SummarySource source,
    required SummaryType selectedType,
    required SummaryLength selectedLength,
    required StudyDifficulty selectedDifficulty,
    required SummaryScope selectedScope,
    required SummaryGenerationState genState,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Source Header
        SummarySourceHeader(source: source),
        const SizedBox(height: AppSpacing.md),

        // Section 1: Target Scope
        Text(
          '1. Target Scope',
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Specify which partition of your material to summarize.',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SummaryScope.values.map((scope) {
            final isSelected = selectedScope == scope;
            return ChoiceChip(
              avatar: Icon(
                scope.icon,
                size: 16,
                color: isSelected ? Colors.white : AppColors.primary,
              ),
              label: Text(scope.label),
              selected: isSelected,
              selectedColor: AppColors.primary,
              backgroundColor: AppColors.surface,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : AppColors.textPrimary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
              ),
              onSelected: (_) {
                ref.read(selectedSummaryScopeProvider.notifier).state = scope;
              },
            );
          }).toList(),
        ),

        const SizedBox(height: AppSpacing.lg),

        // Section 2: Difficulty Level
        Text(
          '2. Educational Depth & Difficulty',
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Preserves essential technical terminology while matching your background.',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: StudyDifficulty.values.map((diff) {
            final isSelected = selectedDifficulty == diff;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  onTap: () {
                    ref.read(selectedStudyDifficultyProvider.notifier).state =
                        diff;
                  },
                  borderRadius: AppSpacing.roundedMd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primaryLight
                          : AppColors.surface,
                      borderRadius: AppSpacing.roundedMd,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          diff.label,
                          style: TextStyle(
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textPrimary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6, left: 4),
          child: Text(
            selectedDifficulty.description,
            style: AppTypography.labelSmall.copyWith(
              color: AppColors.textSecondary,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),

        const SizedBox(height: AppSpacing.xl),

        // Section 3: Summary Format (6 formats)
        Text(
          '3. Choose Summary Format',
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Select the structural presentation style that best fits your study workflow.',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: SummaryType.primaryFormats.length,
          separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, index) {
            final type = SummaryType.primaryFormats[index];
            final isSelected = selectedType == type;

            return AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              borderColor: isSelected ? AppColors.primary : AppColors.border,
              borderWidth: isSelected ? 1.5 : 1,
              onTap: () {
                ref.read(selectedSummaryTypeProvider.notifier).state = type;
              },
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primaryLight
                          : AppColors.background,
                      borderRadius: AppSpacing.roundedSm,
                    ),
                    child: Icon(
                      type.icon,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          type.label,
                          style: AppTypography.titleSmall.copyWith(
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          type.description,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                        width: 2,
                      ),
                    ),
                    child: isSelected
                        ? Center(
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.primary,
                              ),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            );
          },
        ),

        const SizedBox(height: AppSpacing.xl),

        // Section 4: Target Summary Length
        Text(
          '4. Target Length',
          style: AppTypography.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        Row(
          children: SummaryLength.values.map((len) {
            final isSelected = selectedLength == len;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  onTap: () {
                    ref.read(selectedSummaryLengthProvider.notifier).state =
                        len;
                  },
                  borderRadius: AppSpacing.roundedMd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primary : AppColors.surface,
                      borderRadius: AppSpacing.roundedMd,
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                    child: Text(
                      len.label,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : AppColors.textPrimary,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: AppSpacing.xl),

        // Section 5: Concepts & Focus Extraction
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '5. Concepts & Focus Extraction',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: AppSpacing.roundedFull,
              ),
              child: const Text(
                'NOTIFICATION READY',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Choose study components to extract and convert into scheduled notification flashcards.',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        // Concept Switches Card
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              _buildExtractionSwitchTile(
                title: 'Extract Core Concepts & Definitions',
                subtitle: 'Identifies technical vocabulary and foundational laws',
                value: ref.watch(extractKeyConceptsProvider),
                icon: Icons.lightbulb_rounded,
                iconColor: const Color(0xFF3B82F6),
                onChanged: (val) {
                  ref.read(extractKeyConceptsProvider.notifier).state = val;
                },
              ),
              const Divider(height: 16),
              _buildExtractionSwitchTile(
                title: 'Extract Formulas, Laws & Equations',
                subtitle: 'Isolates calculation rules and mathematical principles',
                value: ref.watch(extractFormulasProvider),
                icon: Icons.functions_rounded,
                iconColor: const Color(0xFF8B5CF6),
                onChanged: (val) {
                  ref.read(extractFormulasProvider.notifier).state = val;
                },
              ),
              const Divider(height: 16),
              _buildExtractionSwitchTile(
                title: 'High-Yield Exam Points & Mnemonics',
                subtitle: 'Pinpoints highest-probability test questions',
                value: ref.watch(extractExamPointsProvider),
                icon: Icons.verified_outlined,
                iconColor: const Color(0xFF10B981),
                onChanged: (val) {
                  ref.read(extractExamPointsProvider.notifier).state = val;
                },
              ),
              const Divider(height: 16),
              _buildExtractionSwitchTile(
                title: 'Auto-Schedule Notification Flashcards',
                subtitle: 'Spreads flashcards over user interval (e.g. every 2 hours)',
                value: ref.watch(autoGenerateFlashcardsNotificationProvider),
                icon: Icons.notifications_active_rounded,
                iconColor: const Color(0xFFF59E0B),
                onChanged: (val) {
                  ref.read(autoGenerateFlashcardsNotificationProvider.notifier).state = val;
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: AppSpacing.xxl),

        // Generate Button
        AppButton(
          label: genState.isLoading
              ? 'Generating with AI...'
              : 'Generate Summary',
          icon: Icons.auto_awesome_rounded,
          isLoading: genState.isLoading,
          onPressed: () async {
            final summary = await ref
                .read(summaryGenerationNotifierProvider.notifier)
                .generate(
                  documentId: source.id,
                  documentTitle: source.title,
                  type: selectedType,
                  length: selectedLength,
                  sourceType: source.type,
                  rawText: source.rawText,
                  difficulty: selectedDifficulty,
                  scope: selectedScope,
                );

            if (context.mounted && summary != null) {
              context.pushNamed(
                RouteNames.generatedSummary,
                pathParameters: {'id': source.id},
                extra: source,
              );
            }
          },
        ),

        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }

  Widget _buildExtractionSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required IconData icon,
    required Color iconColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: AppSpacing.roundedSm,
          ),
          child: Icon(icon, color: iconColor, size: 18),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTypography.titleSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          activeTrackColor: AppColors.primary,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
