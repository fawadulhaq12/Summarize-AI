import '../../../../core/widgets/app_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/subject_model.dart';
import '../providers/curriculum_provider.dart';
import '../../../documents/presentation/providers/documents_provider.dart';

class SubjectLibraryScreen extends ConsumerWidget {
  const SubjectLibraryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filteredSubjectsAsync = ref.watch(filteredSubjectsProvider);
    final searchQuery = ref.watch(subjectSearchQueryProvider);

    return Scaffold(
      backgroundColor: AppColors.of(context).background,
      appBar: AppTransparentAppBar(
        title: 'Subject Library',
        fallbackRouteName: RouteNames.home,
        actions: [
          IconButton(
            tooltip: 'Add Subject',
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: AppColors.of(context).primaryAccent,
            ),
            onPressed: () => _showCreateSubjectDialog(context, ref),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Header
          Container(
            color: AppColors.of(context).surface,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            child: TextField(
              onChanged: (val) =>
                  ref.read(subjectSearchQueryProvider.notifier).state = val,
              decoration: InputDecoration(
                hintText: 'Search subjects or descriptions...',
                hintStyle: AppTypography.of(context).bodyMedium!.copyWith(
                  color: AppColors.of(context).textTertiary,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: AppColors.of(context).textTertiary,
                ),
                suffixIcon: searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () =>
                            ref
                                    .read(subjectSearchQueryProvider.notifier)
                                    .state =
                                '',
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                filled: true,
                fillColor: AppColors.of(context).surfaceSubtle,
                border: OutlineInputBorder(
                  borderRadius: AppSpacing.roundedMd,
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Subjects Content
          Expanded(
            child: filteredSubjectsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text(
                  'Error loading subjects: $err',
                  style: AppTypography.of(
                    context,
                  ).bodyMedium!.copyWith(color: AppColors.of(context).error),
                ),
              ),
              data: (subjects) {
                if (subjects.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.menu_book_rounded,
                            size: 64,
                            color: AppColors.of(
                              context,
                            ).textTertiary.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            searchQuery.isEmpty
                                ? 'No Subjects Found'
                                : 'No Matching Subjects',
                            style: AppTypography.of(context).titleMedium!
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            searchQuery.isEmpty
                                ? 'Create your first subject to organize your textbooks and chapters.'
                                : 'Try searching with a different keyword.',
                            textAlign: TextAlign.center,
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: AppColors.of(context).textSecondary,
                                ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          if (searchQuery.isEmpty)
                            ElevatedButton.icon(
                              onPressed: () =>
                                  _showCreateSubjectDialog(context, ref),
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Create Subject'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: subjects.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final subject = subjects[index];
                    return _SubjectCard(
                      subject: subject,
                      onEdit: () =>
                          _showEditSubjectDialog(context, ref, subject),
                      onDelete: () =>
                          _showDeleteConfirmation(context, ref, subject),
                      onExplore: () async {
                        try {
                          final documents = await ref.read(
                            documentsNotifierProvider.future,
                          );
                          if (!context.mounted) return;
                          if (documents.isEmpty) {
                            context.goNamed(RouteNames.documents);
                            return;
                          }
                          final selected = await showDialog<String>(
                            context: context,
                            builder: (dialog) => SimpleDialog(
                              title: Text(
                                'Choose study material for ${subject.name}',
                              ),
                              children: documents
                                  .map(
                                    (doc) => SimpleDialogOption(
                                      onPressed: () =>
                                          Navigator.pop(dialog, doc.id),
                                      child: Text(doc.title),
                                    ),
                                  )
                                  .toList(),
                            ),
                          );
                          if (selected != null && context.mounted) {
                            context.pushNamed(
                              RouteNames.chapters,
                              pathParameters: {'id': selected},
                            );
                          }
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showFeedback(
                              'Could not load your documents. Please try again.',
                              tone: FeedbackTone.error,
                            );
                          }
                        }
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateSubjectDialog(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Subject'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
    );
  }

  void _showCreateSubjectDialog(BuildContext context, WidgetRef ref) {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    int selectedColor = 0xFF3B82F6;

    final colorOptions = [
      0xFF3B82F6, // Blue
      0xFF10B981, // Emerald
      0xFF8B5CF6, // Purple
      0xFFF59E0B, // Amber
      0xFFEC4899, // Pink
      0xFF06B6D4, // Cyan
    ];

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(
              'Create New Subject',
              style: AppTypography.of(context).titleMedium!,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Subject Name *',
                      hintText: 'e.g. Pharmacology, Anatomy',
                    ),
                    autofocus: true,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                      hintText: 'e.g. Drug mechanisms & kinetics',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Color Tag',
                    style: AppTypography.of(
                      context,
                    ).bodySmall!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: colorOptions.map((c) {
                      final isSelected = selectedColor == c;
                      return GestureDetector(
                        onTap: () => setState(() => selectedColor = c),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: isSelected
                                ? Border.all(
                                    color: AppColors.of(context).textPrimary,
                                    width: 3,
                                  )
                                : null,
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  size: 20,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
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
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  Navigator.of(dialogCtx).pop();
                  await ref
                      .read(subjectsNotifierProvider.notifier)
                      .createSubject(
                        name: name,
                        description: descCtrl.text.trim(),
                        colorValue: selectedColor,
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showFeedback(
                      'Subject "$name" created successfully!',
                      tone: FeedbackTone.success,
                    );
                  }
                },
                child: const Text('Create'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditSubjectDialog(
    BuildContext context,
    WidgetRef ref,
    SubjectModel subject,
  ) {
    final nameCtrl = TextEditingController(text: subject.name);
    final descCtrl = TextEditingController(text: subject.description);
    int selectedColor = subject.colorValue;

    final colorOptions = [
      0xFF3B82F6,
      0xFF10B981,
      0xFF8B5CF6,
      0xFFF59E0B,
      0xFFEC4899,
      0xFF06B6D4,
    ];

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text(
              'Edit Subject',
              style: AppTypography.of(context).titleMedium!,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Subject Name *',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                    maxLines: 2,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Color Tag',
                    style: AppTypography.of(
                      context,
                    ).bodySmall!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: colorOptions.map((c) {
                      final isSelected = selectedColor == c;
                      return GestureDetector(
                        onTap: () => setState(() => selectedColor = c),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: Color(c),
                            shape: BoxShape.circle,
                            border: isSelected
                                ? Border.all(
                                    color: AppColors.of(context).textPrimary,
                                    width: 3,
                                  )
                                : null,
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check,
                                  size: 20,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  Navigator.of(dialogCtx).pop();
                  await ref
                      .read(subjectsNotifierProvider.notifier)
                      .updateSubject(
                        subject.copyWith(
                          name: name,
                          description: descCtrl.text.trim(),
                          colorValue: selectedColor,
                        ),
                      );
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
    SubjectModel subject,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Subject?'),
        content: Text(
          'Are you sure you want to delete "${subject.name}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.of(context).error,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.of(dialogCtx).pop();
              await ref
                  .read(subjectsNotifierProvider.notifier)
                  .deleteSubject(subject.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showFeedback(
                  'Subject "${subject.name}" deleted.',
                  tone: FeedbackTone.success,
                );
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  final SubjectModel subject;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onExplore;

  const _SubjectCard({
    required this.subject,
    required this.onEdit,
    required this.onDelete,
    required this.onExplore,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Color strip top
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: subject.color,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: subject.color.withValues(alpha: 0.12),
                        borderRadius: AppSpacing.roundedSm,
                      ),
                      child: Icon(
                        Icons.school_rounded,
                        color: subject.color,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            subject.name,
                            style: AppTypography.of(context).titleMedium!
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (subject.description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              subject.description,
                              style: AppTypography.of(context).bodySmall!
                                  .copyWith(
                                    color: AppColors.of(context).textSecondary,
                                  ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 20,
                        color: AppColors.of(context).textSecondary,
                      ),
                      onSelected: (val) {
                        if (val == 'edit') onEdit();
                        if (val == 'delete') onDelete();
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text('Rename & Edit'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete',
                            style: TextStyle(
                              color: AppColors.of(context).error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Progress Bar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Learning Mastery',
                      style: AppTypography.of(context).labelSmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                      ),
                    ),
                    Text(
                      '${subject.progressPercentage}%',
                      style: AppTypography.of(context).labelSmall!.copyWith(
                        color: subject.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: AppSpacing.roundedFull,
                  child: LinearProgressIndicator(
                    value: subject.progressPercentage / 100.0,
                    backgroundColor: AppColors.of(context).surfaceSubtle,
                    valueColor: AlwaysStoppedAnimation<Color>(subject.color),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Bottom actions
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.description_outlined,
                          size: 16,
                          color: AppColors.of(context).textTertiary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${subject.documentCount} ${subject.documentCount == 1 ? "Book" : "Books"}',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                          ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: onExplore,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                      label: const Text('Explore Chapters'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.of(context).primaryLight,
                        foregroundColor: AppColors.of(context).primaryAccent,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 36),
                        textStyle: AppTypography.of(
                          context,
                        ).labelSmall!.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
