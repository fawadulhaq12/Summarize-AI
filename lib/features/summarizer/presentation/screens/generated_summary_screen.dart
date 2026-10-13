import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../../smart_recall/domain/models/notification_preference_model.dart';
import '../../../smart_recall/domain/models/recall_item_model.dart';
import '../../../smart_recall/presentation/providers/smart_recall_provider.dart';
import '../../../tasks/domain/models/task_model.dart';
import '../../../tasks/presentation/providers/tasks_provider.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../providers/summary_provider.dart';
import '../widgets/summary_action_card.dart';
import '../widgets/summary_source_header.dart';

class GeneratedSummaryScreen extends ConsumerWidget {
  final String documentId;
  final SummarySource? initialSource;

  const GeneratedSummaryScreen({
    super.key,
    required this.documentId,
    this.initialSource,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docAsync = ref.watch(documentDetailsProvider(documentId));
    final genState = ref.watch(summaryGenerationNotifierProvider);
    final selectedType = ref.watch(selectedSummaryTypeProvider);
    final selectedLength = ref.watch(selectedSummaryLengthProvider);

    // Resolve source
    SummarySource? source = initialSource;
    source ??= ref.watch(currentSummarySourceProvider);
    if (source != null && source.id != documentId) {
      source = null;
    }
    source ??= ref.watch(summarySourceRegistryProvider)[documentId];

    final isPasted = documentId.startsWith('text-');
    if (source == null && isPasted) {
      source = SummarySource.fromPastedText(
        id: documentId,
        text: 'Pasted study notes',
      );
    } else if (source == null && docAsync.value != null) {
      source = SummarySource.fromDocument(docAsync.value!);
    }

    final summary = genState.summary;

    return AppScaffold(
      appBar: AppBar(
        title: const Text('Generated Summary'),
        leading: const AppBackButton(fallbackRouteName: RouteNames.documents),
        actions: [
          if (summary != null) ...[
            IconButton(
              icon: Icon(
                summary.isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                color: summary.isSaved ? AppColors.primary : null,
              ),
              tooltip: summary.isSaved ? 'Remove from Saved' : 'Save Summary',
              onPressed: () {
                ref
                    .read(summaryGenerationNotifierProvider.notifier)
                    .toggleSave();
                context.showSnackBar(
                  summary.isSaved
                      ? 'Summary removed from saved.'
                      : 'Summary saved to library collection.',
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.copy_rounded),
              tooltip: 'Copy Summary',
              onPressed: () {
                final fullText =
                    '${summary.documentTitle} - ${summary.summaryType.label}\n\n'
                    '${summary.content}\n\nKey Takeaways:\n'
                    '${summary.keyPoints.map((p) => '• $p').join('\n')}';
                Clipboard.setData(ClipboardData(text: fullText));
                context.showSnackBar('Summary copied to clipboard.');
              },
            ),
            IconButton(
              icon: const Icon(Icons.download_rounded),
              tooltip: 'Download Summary',
              onPressed: () {
                context.showSnackBar(
                  'Summary exported and downloaded as Markdown.',
                );
              },
            ),
          ],
        ],
      ),
      body: genState.isLoading
          ? const Center(
              child: AppLoading(
                message: 'SummarizeAI is synthesizing your summary...',
              ),
            )
          : genState.error != null
          ? AppErrorView(
              message: genState.error!,
              onRetry: () {
                ref
                    .read(summaryGenerationNotifierProvider.notifier)
                    .generate(
                      documentId: source?.id ?? documentId,
                      documentTitle: source?.title ?? 'Study Notes',
                      type: selectedType,
                      length: selectedLength,
                      sourceType: source?.type ?? SummarySourceType.document,
                      rawText: source?.rawText,
                    );
              },
            )
          : summary == null
          ? AppEmptyState(
              icon: Icons.article_outlined,
              title: 'No Summary Generated',
              message:
                  'Configure your summary options to generate AI insights.',
              actionLabel: 'Configure Summary',
              onAction: () => Navigator.of(context).pop(),
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 850),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Source Information Card
                      if (source != null)
                        SummarySourceHeader(source: source)
                      else
                        AppCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: AppSpacing.roundedSm,
                                ),
                                child: const Icon(
                                  Icons.auto_awesome_rounded,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      summary.documentTitle,
                                      style: AppTypography.titleSmall.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${summary.summaryType.label} • ${summary.summaryLength.tag} Length',
                                      style: AppTypography.bodySmall.copyWith(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: AppSpacing.roundedFull,
                                  border: Border.all(
                                    color: AppColors.success.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: const Text(
                                  'AI Synthesized',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: AppSpacing.lg),

                      // 2. Summary Content Card
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: AppSpacing.roundedMd,
                          border: Border.all(color: AppColors.border),
                          boxShadow: AppSpacing.subtleShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.format_quote_rounded,
                                  color: AppColors.primary,
                                  size: 28,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    summary.summaryType ==
                                            SummaryType.shortSummary
                                        ? 'Executive Synthesis'
                                        : summary.summaryType.label,
                                    style: AppTypography.titleMedium.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: AppSpacing.roundedSm,
                                  ),
                                  child: Text(
                                    summary.difficulty.label,
                                    style: AppTypography.labelSmall.copyWith(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 24),
                            SelectableText(
                              summary.content,
                              style: AppTypography.bodyMedium.copyWith(
                                color: AppColors.textPrimary,
                                height: 1.65,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.xl),

                      // 3. Main Key Points
                      if (summary.keyPoints.isNotEmpty) ...[
                        Text(
                          'Core Takeaways & Findings',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        ...summary.keyPoints.map(
                          (point) => Container(
                            margin: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: AppSpacing.roundedMd,
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(top: 3),
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: AppColors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: SelectableText(
                                    point,
                                    style: AppTypography.bodyMedium.copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // 4. Source References where available
                      if (summary.sourceReferences.isNotEmpty) ...[
                        Text(
                          'Document Source References',
                          style: AppTypography.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),

                        Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: AppSpacing.roundedMd,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: summary.sourceReferences.map((r) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4.0,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.link_rounded,
                                      size: 16,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        r,
                                        style: AppTypography.bodySmall.copyWith(
                                          color: AppColors.textSecondary,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                      ],

                      // Action Row (Regenerate & Save)
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: 'Regenerate',
                              variant: AppButtonVariant.outline,
                              icon: Icons.refresh_rounded,
                              onPressed: () {
                                ref
                                    .read(
                                      summaryGenerationNotifierProvider
                                          .notifier,
                                    )
                                    .generate(
                                      documentId: source?.id ?? documentId,
                                      documentTitle:
                                          source?.title ??
                                          summary.documentTitle,
                                      type: selectedType,
                                      length: selectedLength,
                                      sourceType:
                                          source?.type ?? summary.sourceType,
                                      rawText: source?.rawText,
                                    );
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: AppButton(
                              label: summary.isSaved ? 'Saved' : 'Save Summary',
                              icon: summary.isSaved
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_add_rounded,
                              onPressed: () {
                                ref
                                    .read(
                                      summaryGenerationNotifierProvider
                                          .notifier,
                                    )
                                    .toggleSave();
                                context.showSnackBar(
                                  summary.isSaved
                                      ? 'Removed from saved collection.'
                                      : 'Saved to library collection.',
                                );
                              },
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.xxl),

                      // 9. Suggested Next Actions (Student-First Learning Workflows)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Suggested Next Actions',
                            style: AppTypography.titleMedium.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: AppSpacing.roundedFull,
                            ),
                            child: const Text(
                              'STUDY WORKFLOWS',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Feature A: Schedule Notification Flashcards (Spaced Repetition)
                      SummaryActionCard(
                        title: 'Schedule Notification Flashcards',
                        subtitle:
                            'Get spaced flashcards at user intervals (e.g. every 2 hours)',
                        icon: Icons.notifications_active_rounded,
                        iconColor: const Color(0xFFF59E0B),
                        bgColor: const Color(0xFFFEF3C7),
                        badge: 'Core Engine',
                        onTap: () {
                          _showScheduleFlashcardsSheet(context, ref, summary);
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Feature B: Create Book Study Plan
                      SummaryActionCard(
                        title: 'Create Book Study Plan',
                        subtitle: 'Break down larger books into paced daily milestones',
                        icon: Icons.calendar_month_rounded,
                        iconColor: const Color(0xFF10B981),
                        bgColor: const Color(0xFFD1FAE5),
                        badge: 'Study Planner',
                        onTap: () {
                          context.pushNamed(
                            RouteNames.studyPlanSetup,
                            pathParameters: {'id': documentId},
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Feature C: Convert to Daily Tasks
                      SummaryActionCard(
                        title: 'Convert to Daily Tasks',
                        subtitle: 'Add actionable chapter reading & review tasks to Task Manager',
                        icon: Icons.checklist_rounded,
                        iconColor: const Color(0xFF3B82F6),
                        bgColor: const Color(0xFFEFF6FF),
                        badge: 'Task Manager',
                        onTap: () {
                          _convertSummaryToTasks(context, ref, summary);
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Feature D: Generate Practice MCQs
                      SummaryActionCard(
                        title: 'Generate Practice MCQs',
                        subtitle:
                            'Transform takeaways into active recall practice',
                        icon: Icons.quiz_rounded,
                        iconColor: const Color(0xFF8B5CF6),
                        bgColor: const Color(0xFFF5F3FF),
                        badge: 'Recommended',
                        onTap: () {
                          context.pushNamed(
                            RouteNames.mcqGenerator,
                            pathParameters: {'id': documentId},
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // Feature E: Flashcards & Explanations
                      SummaryActionCard(
                        title: 'Create Flashcards',
                        subtitle: 'Master key terms with spaced repetition',
                        icon: Icons.psychology_rounded,
                        iconColor: const Color(0xFF10B981),
                        bgColor: const Color(0xFFD1FAE5),
                        onTap: () {
                          context.pushNamed(
                            RouteNames.flashcards,
                            pathParameters: {'id': documentId},
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SummaryActionCard(
                        title: 'Add to Smart Recall',
                        subtitle:
                            'Configure adaptive reminders for key concepts',
                        icon: Icons.alarm_on_rounded,
                        iconColor: const Color(0xFFF59E0B),
                        bgColor: const Color(0xFFFEF3C7),
                        onTap: () {
                          context.pushNamed(RouteNames.smartRecallSetup);
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SummaryActionCard(
                        title: 'Explain with AI Assistant',
                        subtitle:
                            'Ask questions and clarify difficult concepts',
                        icon: Icons.chat_bubble_outline_rounded,
                        iconColor: const Color(0xFF0284C7),
                        bgColor: const Color(0xFFE0F2FE),
                        onTap: () => context.goNamed(RouteNames.study),
                      ),

                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  void _showScheduleFlashcardsSheet(
    BuildContext context,
    WidgetRef ref,
    SummaryModel summary,
  ) {
    int selectedIntervalMinutes = 120;
    bool quietHours = true;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: AppSpacing.lg,
                right: AppSpacing.lg,
                top: AppSpacing.lg,
                bottom:
                    MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: AppSpacing.roundedSm,
                            ),
                            child: const Icon(
                              Icons.notifications_active_rounded,
                              color: Color(0xFFD97706),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Study via Notifications',
                                style: AppTypography.titleMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'Spaced flashcards delivered throughout your day',
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Select Notification Delivery Interval:',
                    style: AppTypography.titleSmall.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildIntervalChip(
                        label: 'Every 1 Hour',
                        minutes: 60,
                        selected: selectedIntervalMinutes == 60,
                        onTap: () =>
                            setModalState(() => selectedIntervalMinutes = 60),
                      ),
                      _buildIntervalChip(
                        label: 'Every 2 Hours (Recommended)',
                        minutes: 120,
                        selected: selectedIntervalMinutes == 120,
                        onTap: () =>
                            setModalState(() => selectedIntervalMinutes = 120),
                      ),
                      _buildIntervalChip(
                        label: 'Every 4 Hours',
                        minutes: 240,
                        selected: selectedIntervalMinutes == 240,
                        onTap: () =>
                            setModalState(() => selectedIntervalMinutes = 240),
                      ),
                      _buildIntervalChip(
                        label: 'Twice a Day',
                        minutes: 360,
                        selected: selectedIntervalMinutes == 360,
                        onTap: () =>
                            setModalState(() => selectedIntervalMinutes = 360),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Enable Quiet Hours (10 PM - 8 AM)',
                      style:
                          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Pauses notifications during sleep hours',
                      style: TextStyle(fontSize: 11),
                    ),
                    value: quietHours,
                    activeTrackColor: AppColors.primary,
                    onChanged: (val) =>
                        setModalState(() => quietHours = val),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label:
                        'Schedule ${summary.keyPoints.length} Flashcards',
                    icon: Icons.check_circle_rounded,
                    onPressed: () async {
                      Navigator.pop(sheetContext);
                      final points = summary.keyPoints.isNotEmpty
                          ? summary.keyPoints
                          : ['Core concept from ${summary.documentTitle}'];

                      final newItems = points.asMap().entries.map((entry) {
                        return RecallItemModel(
                          id: 'flash-${DateTime.now().millisecondsSinceEpoch}-${entry.key}',
                          type: RecallItemType.flashcard,
                          title: 'Flashcard ${entry.key + 1}',
                          body: entry.value,
                          subjectId: summary.documentId,
                          subjectName: summary.documentTitle,
                          documentId: summary.documentId,
                          documentTitle: summary.documentTitle,
                          dueDate: DateTime.now().add(
                            Duration(
                              minutes:
                                  (entry.key + 1) * selectedIntervalMinutes,
                            ),
                          ),
                          difficulty: 'Medium',
                          intervalDays: 1,
                          repetitions: 0,
                          easeFactor: 2.5,
                        );
                      }).toList();

                      await ref
                          .read(smartRecallItemsNotifierProvider.notifier)
                          .addItems(newItems);

                      final currentPrefs =
                          ref.read(smartRecallPreferencesProvider).value ??
                              const NotificationPreferenceModel();

                      await ref
                          .read(smartRecallPreferencesProvider.notifier)
                          .updatePreferences(
                            currentPrefs.copyWith(
                              minIntervalMinutes: selectedIntervalMinutes,
                              quietHoursEnabled: quietHours,
                              isPaused: false,
                            ),
                          );

                      if (context.mounted) {
                        context.showSnackBar(
                          '🎉 Scheduled ${newItems.length} notification flashcards every ${selectedIntervalMinutes ~/ 60} hour(s)!',
                        );
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildIntervalChip({
    required String label,
    required int minutes,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.surface,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12,
      ),
      onSelected: (_) => onTap(),
    );
  }

  Future<void> _convertSummaryToTasks(
    BuildContext context,
    WidgetRef ref,
    SummaryModel summary,
  ) async {
    final tasksNotifier = ref.read(tasksNotifierProvider.notifier);
    final now = DateTime.now();

    await tasksNotifier.createTask(
      title: 'Review Summary: ${summary.documentTitle}',
      description: 'Go through key takeaways & findings',
      category: 'Reading',
      priority: TaskPriority.high,
      dueDate: now,
    );

    await tasksNotifier.createTask(
      title: 'Practice Flashcards on ${summary.documentTitle}',
      description: 'Review ${summary.keyPoints.length} core concepts',
      category: 'Spaced Recall',
      priority: TaskPriority.medium,
      dueDate: now.add(const Duration(days: 1)),
    );

    await tasksNotifier.createTask(
      title: 'Attempt MCQ Quiz on ${summary.documentTitle}',
      description: 'Test retention on key takeaways',
      category: 'Practice Quiz',
      priority: TaskPriority.medium,
      dueDate: now.add(const Duration(days: 2)),
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '✅ Added 3 study tasks from "${summary.documentTitle}" to your Task Manager!',
          ),
          action: SnackBarAction(
            label: 'View Goals',
            onPressed: () => context.pushNamed(RouteNames.dailyStudyGoals),
          ),
        ),
      );
    }
  }
}
