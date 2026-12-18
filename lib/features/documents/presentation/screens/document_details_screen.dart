import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/services/summary_export_service.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/document_model.dart';
import '../providers/documents_provider.dart';

class DocumentDetailsScreen extends ConsumerWidget {
  final String documentId;

  const DocumentDetailsScreen({super.key, required this.documentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docAsync = ref.watch(documentDetailsProvider(documentId));

    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Document Details',
        fallbackRouteName: RouteNames.documents,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Rename',
            onPressed: () {
              final doc = docAsync.value;
              if (doc != null) {
                _showRenameDialog(context, ref, doc);
              }
            },
          ),
          IconButton(
            icon: Icon(
              Icons.delete_outline_rounded,
              color: AppColors.of(context).error,
            ),
            tooltip: 'Delete',
            onPressed: () {
              final doc = docAsync.value;
              if (doc != null) {
                _showDeleteDialog(context, ref, doc);
              }
            },
          ),
        ],
      ),
      body: docAsync.when(
        loading: () => const Center(
          child: AppLoading(message: 'Loading document details...'),
        ),
        error: (err, _) => AppErrorView(
          message: 'Failed to load document: $err',
          onRetry: () => ref.invalidate(documentDetailsProvider(documentId)),
        ),
        data: (doc) {
          if (doc == null) {
            return const Center(child: Text('Document not found.'));
          }

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Card
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Column(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: doc.type.backgroundColor,
                              borderRadius: AppSpacing.roundedMd,
                              boxShadow: AppSpacing.subtleShadow,
                            ),
                            child: Icon(
                              doc.type.icon,
                              color: doc.type.color,
                              size: 40,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            doc.title,
                            style: AppTypography.of(context).headlineMedium!
                                .copyWith(fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              _BadgeChip(
                                label: doc.formatLabel,
                                color: doc.type.color,
                                bgColor: doc.type.backgroundColor,
                              ),
                              _BadgeChip(
                                label: doc.status.label,
                                color: doc.status.color,
                                bgColor: doc.status.color.withValues(
                                  alpha: 0.12,
                                ),
                              ),
                              if (doc.isDemo)
                                _BadgeChip(
                                  label: 'Demo Document',
                                  color: AppColors.primary,
                                  bgColor: AppColors.of(context).primaryLight,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // File Metadata Grid
                    Text(
                      'Metadata & Specifications',
                      style: AppTypography.of(
                        context,
                      ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.of(context).surface,
                        borderRadius: AppSpacing.roundedMd,
                        border: Border.all(color: AppColors.of(context).border),
                      ),
                      child: Column(
                        children: [
                          _MetadataRow(
                            icon: Icons.folder_zip_outlined,
                            label: doc.isDemo ? 'File Size' : 'Extracted text size',
                            value: doc.formattedSize,
                          ),
                          const Divider(height: 16),
                          _MetadataRow(
                            icon: Icons.calendar_today_outlined,
                            label: 'Uploaded On',
                            value: doc.formattedDate,
                          ),
                          const Divider(height: 16),
                          _MetadataRow(
                            icon: Icons.auto_stories_outlined,
                            label: 'Pages',
                            value: doc.pageCount == null ? 'Unavailable' : '${doc.pageCount} pages',
                          ),
                          const Divider(height: 16),
                          _MetadataRow(
                            icon: Icons.verified_outlined,
                            label: 'Processing Status',
                            value: doc.status.label,
                            valueColor: doc.status.color,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),
                    if (doc.materials.isNotEmpty) ...[
                      Text('Saved Study Material', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      AppCard(child: Column(children: [for (final item in doc.materials) ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(item.title), subtitle: Text(item.label), trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          if (item.planId != null) { context.pushNamed('studySession', pathParameters: {'planId': item.planId!, 'sessionId': item.id}); }
                          else if (item.mode == 'summary') { context.pushNamed(RouteNames.generatedSummary, pathParameters: {'id': item.id}); }
                          else if (item.mode == 'quiz') { context.pushNamed(RouteNames.mcqPractice, pathParameters: {'sessionId': item.id}); }
                          else if (item.mode == 'flashcards') { context.pushNamed(RouteNames.flashcards, pathParameters: {'id': doc.id}); }
                        },
                      )])),
                      const SizedBox(height: AppSpacing.xl),
                    ],

                    // Primary AI & Study Actions
                    Text(
                      'AI & Study Actions',
                      style: AppTypography.of(
                        context,
                      ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isCompact = constraints.maxWidth < 600;
                        final crossAxisCount = isCompact ? 1 : 2;

                        return GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: crossAxisCount,
                          mainAxisSpacing: AppSpacing.md,
                          crossAxisSpacing: AppSpacing.md,
                          childAspectRatio: isCompact ? 3.4 : 2.5,
                          children: [
                            _ActionCard(
                              title: 'View Document',
                              subtitle: 'Interactive reader & zoom',
                              icon: Icons.visibility_rounded,
                              iconColor: AppColors.of(context).primaryAccent,
                              bgColor: AppColors.of(context).primaryLight,
                              onTap: () {
                                context.pushNamed(
                                  RouteNames.documentPreview,
                                  pathParameters: {'id': doc.id},
                                );
                              },
                            ),
                            if (!doc.sourceOnly) ...[
                            _ActionCard(
                              title: 'Generate Summary',
                              subtitle: 'Concise, detailed, or notes',
                              icon: Icons.auto_awesome_rounded,
                              iconColor: AppColors.of(
                                context,
                              ).foreground(const Color(0xFF8B5CF6)),
                              bgColor: const Color(0xFFEDE9FE),
                              onTap: () {
                                context.pushNamed(
                                  RouteNames.summarize,
                                  extra: {'documentId': doc.id},
                                );
                              },
                            ),
                            _ActionCard(
                              title: 'Extract Key Concepts',
                              subtitle: 'Important definitions & ideas',
                              icon: Icons.psychology_rounded,
                              iconColor: const Color(0xFF10B981),
                              bgColor: const Color(0xFFD1FAE5),
                              onTap: () {
                                context.pushNamed(
                                  RouteNames.keyConcepts,
                                  pathParameters: {'id': doc.id},
                                );
                              },
                            ),
                            _ActionCard(
                              title: 'Generate MCQs',
                              subtitle: 'Practice test questions',
                              icon: Icons.quiz_rounded,
                              iconColor: AppColors.of(
                                context,
                              ).foreground(const Color(0xFFF59E0B)),
                              bgColor: const Color(0xFFFEF3C7),
                              onTap: () {
                                context.pushNamed(
                                  RouteNames.mcqGenerator,
                                  pathParameters: {'id': doc.id},
                                );
                              },
                            ),
                            _ActionCard(
                              title: 'Generate Flashcards',
                              subtitle: 'Spaced repetition cards',
                              icon: Icons.style_rounded,
                              iconColor: const Color(0xFF06B6D4),
                              bgColor: const Color(0xFFCFFAFE),
                              onTap: () {
                                context.pushNamed(
                                  RouteNames.flashcards,
                                  pathParameters: {'id': doc.id},
                                );
                              },
                            ),
                            _ActionCard(
                              title: 'Check Plagiarism',
                              subtitle: 'Originality score & sources',
                              icon: Icons.fact_check_rounded,
                              iconColor: AppColors.of(
                                context,
                              ).foreground(const Color(0xFFEC4899)),
                              bgColor: const Color(0xFFFCE7F3),
                              onTap: () {
                                context.pushNamed(RouteNames.plagiarism, queryParameters: {'documentId': doc.id});
                              },
                            ),
                            _ActionCard(
                              title: 'Chat with Document',
                              subtitle: 'Ask questions & cite answers',
                              icon: Icons.chat_bubble_outline_rounded,
                              iconColor: AppColors.of(
                                context,
                              ).foreground(const Color(0xFF6366F1)),
                              bgColor: const Color(0xFFE0E7FF),
                              onTap: () {
                                context.pushNamed(
                                  'studyCenter',
                                  queryParameters: {'documentId': doc.id},
                                );
                              },
                            ),
                            ],
                            _ActionCard(
                              title: 'Download for Offline',
                              subtitle: 'Save text to device storage',
                              icon: Icons.download_rounded,
                              iconColor: AppColors.of(context).textSecondary,
                              bgColor: AppColors.of(context).background,
                              onTap: () async {
                                final text = doc.extractedText;
                                if (text == null || text.trim().isEmpty) {
                                  context.showSnackBar('No extracted text is available to save.');
                                  return;
                                }
                                final name = doc.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').replaceFirst(RegExp(r'\.[^.]+$'), '');
                                final result = await const SummaryExportService().exportText(content: text, fileName: '$name.txt');
                                if (!context.mounted || result.isCancelled) return;
                                context.showSnackBar(result.isSuccess ? 'Document text downloaded for offline study.' : 'Could not save document text. Please try again.');
                              },
                            ),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showRenameDialog(
    BuildContext context,
    WidgetRef ref,
    DocumentModel doc,
  ) {
    final controller = TextEditingController(text: doc.title);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Rename Document'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'New Document Title',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newTitle = controller.text.trim();
              if (newTitle.isNotEmpty) {
                try { await ref
                    .read(documentsNotifierProvider.notifier)
                    .renameDocument(doc.id, newTitle);
                if (!context.mounted) return;
                ref.invalidate(documentDetailsProvider(doc.id));
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                context.showSnackBar('Document renamed successfully.');
                } catch (_) { if (context.mounted) context.showSnackBar('Could not rename this document. Please retry.'); }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(
    BuildContext context,
    WidgetRef ref,
    DocumentModel doc,
  ) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Document?'),
        content: Text(
          'Are you sure you want to permanently remove "${doc.title}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.of(context).error,
            ),
            onPressed: () async {
              try { await ref
                  .read(documentsNotifierProvider.notifier)
                  .deleteDocument(doc.id);
              if (!context.mounted) return;
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
              context.goNamed(RouteNames.documents);
              context.showSnackBar('Document deleted.');
              } catch (_) { if (context.mounted) context.showSnackBar('Could not delete this document. Linked material may need to be removed first.'); }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _MetadataRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.of(context).textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            label,
            style: AppTypography.of(
              context,
            ).bodyMedium!.copyWith(color: AppColors.of(context).textSecondary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: Text(
            value,
            style: AppTypography.of(context).titleSmall!.copyWith(
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.of(context).textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String label;
  final Color color;
  final Color bgColor;

  const _BadgeChip({
    required this.label,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppSpacing.roundedFull,
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final VoidCallback onTap;

  const _ActionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: AppSpacing.roundedSm,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: AppTypography.of(
                    context,
                  ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    color: AppColors.of(context).textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: AppColors.of(context).textTertiary,
          ),
        ],
      ),
    );
  }
}
