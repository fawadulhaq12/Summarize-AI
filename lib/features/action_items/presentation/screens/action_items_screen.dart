import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../summarizer/presentation/providers/summary_provider.dart';
import '../providers/action_items_provider.dart';
import '../widgets/action_item_card.dart';

class ActionItemsScreen extends ConsumerStatefulWidget {
  final String documentId;
  final String? initialTitle;
  final List<String>? initialKeyPoints;

  const ActionItemsScreen({
    super.key,
    required this.documentId,
    this.initialTitle,
    this.initialKeyPoints,
  });

  @override
  ConsumerState<ActionItemsScreen> createState() => _ActionItemsScreenState();
}

class _ActionItemsScreenState extends ConsumerState<ActionItemsScreen> {
  bool _isConverting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadActionItems();
    });
  }

  void _loadActionItems() {
    final activeSummary = ref.read(summaryGenerationNotifierProvider).summary;
    final content =
        activeSummary?.content ??
        'Review strategic roadmap, complete AI quick summarizer integration, test mode switcher toggles, and verify task conversion.';
    final title =
        widget.initialTitle ?? activeSummary?.documentTitle ?? 'Study Document';
    final keyPoints = widget.initialKeyPoints ?? activeSummary?.keyPoints;

    ref
        .read(actionItemsNotifierProvider(widget.documentId).notifier)
        .extract(
          summaryId: activeSummary?.id ?? 'sum-${widget.documentId}',
          content: content,
          documentTitle: title,
          keyPoints: keyPoints,
        );
  }

  Future<void> _handleConvertTasks() async {
    setState(() => _isConverting = true);
    try {
      final notifier = ref.read(
        actionItemsNotifierProvider(widget.documentId).notifier,
      );
      final count = await notifier.convertApprovedToTasks();

      if (mounted) {
        setState(() => _isConverting = false);
        if (count > 0) {
          context.showSnackBar(
            '$count action ${count == 1 ? "item" : "items"} successfully converted into tasks!',
          );
          _showConversionSuccessDialog(count);
        } else {
          context.showSnackBar('No items were selected for task conversion.');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isConverting = false);
        context.showSnackBar('Couldn’t convert the selected items. Please try again.', isError: true);
      }
    }
  }

  void _showConversionSuccessDialog(int count) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: AppColors.of(context).success,
            ),
            const SizedBox(width: 8),
            const Text('Tasks Created'),
          ],
        ),
        content: Text(
          '$count approved action ${count == 1 ? "item has" : "items have"} been scheduled into your Task Management pipeline.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Stay Here'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.goNamed(RouteNames.tasks);
            },
            child: const Text('View in Tasks'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(actionItemsNotifierProvider(widget.documentId));
    final notifier = ref.read(
      actionItemsNotifierProvider(widget.documentId).notifier,
    );

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Action Items',
        fallbackRouteName: RouteNames.documents,
        actions: [
          if (state.items.isNotEmpty)
            TextButton(
              onPressed: () => notifier.setAllSelected(!state.allSelected),
              child: Text(
                state.allSelected ? 'Deselect All' : 'Select All',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      bottomNavigationBar: state.items.isNotEmpty
          ? Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.of(context).surface,
                border: Border(
                  top: BorderSide(color: AppColors.of(context).border),
                ),
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${state.selectedItems.length} of ${state.items.length} Selected',
                            style: AppTypography.of(
                              context,
                            ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Review and convert to tasks',
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: AppColors.of(context).textSecondary,
                                  fontSize: 11,
                                ),
                          ),
                        ],
                      ),
                    ),
                    AppButton(
                      label: _isConverting
                          ? 'Converting...'
                          : 'Convert to Tasks',
                      icon: Icons.task_alt_rounded,
                      isLoading: _isConverting,
                      onPressed: state.hasSelection && !_isConverting
                          ? _handleConvertTasks
                          : null,
                    ),
                  ],
                ),
              ),
            )
          : null,
      body: state.isLoading
          ? const Center(
              child: AppLoading(message: 'Extracting proposed action items...'),
            )
          : state.error != null
          ? AppErrorView(message: state.error!, onRetry: _loadActionItems)
          : state.items.isEmpty
          ? AppEmptyState(
              icon: Icons.checklist_rounded,
              title: 'No Action Items Extracted',
              message:
                  'We could not extract explicit actionable items from this content.',
              actionLabel: 'Back to Summary',
              onAction: () => Navigator.of(context).pop(),
            )
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Context Banner
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.of(context)
                              .tintedSurface(const Color(0xFFFEF3C7))
                              .withValues(alpha: 0.6),
                          borderRadius: AppSpacing.roundedMd,
                          border: Border.all(
                            color: const Color(
                              0xFFD97706,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.lightbulb_outline_rounded,
                              color: Color(0xFFD97706),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'AI Extracted: Review each proposed item, customize priority and deadlines, and approve items to schedule them as tasks.',
                                style: AppTypography.of(context).bodySmall!
                                    .copyWith(
                                      color: AppColors.of(
                                        context,
                                      ).foreground(const Color(0xFF92400E)),
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      Text(
                        'Proposed Action Deliverables',
                        style: AppTypography.of(
                          context,
                        ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: state.items.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final item = state.items[index];
                          return ActionItemCard(
                            item: item,
                            onSelected: (_) =>
                                notifier.toggleSelection(item.id),
                            onEdit: (updated) => notifier.updateItem(updated),
                          );
                        },
                      ),

                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
