import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../navigation/presentation/widgets/app_drawer.dart';
import '../../domain/models/document_model.dart';
import '../providers/documents_provider.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final docsAsync = ref.watch(documentsNotifierProvider);
    final filteredDocs = ref.watch(filteredDocumentsProvider);
    final selectedFilter = ref.watch(selectedDocumentFilterProvider);

    return AppScaffold(
      drawer: context.isMobile ? const AppDrawer() : null,
      appBar: AppBar(
        title: const Text('My Documents'),
        actions: [
          IconButton(
            tooltip: 'Subject Library',
            icon: const Icon(Icons.school_rounded, color: AppColors.primary),
            onPressed: () {
              context.pushNamed(RouteNames.subjects);
            },
          ),
          IconButton(
            tooltip: 'Refresh library',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.read(documentsNotifierProvider.notifier).refresh();
            },
          ),
          IconButton(
            tooltip: 'Upload Document',
            icon: const Icon(Icons.upload_file_rounded),
            onPressed: () {
              context.pushNamed(RouteNames.uploadDocument);
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'documents_fab',
        onPressed: () {
          context.pushNamed(RouteNames.uploadDocument);
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Upload Document',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            children: [
              // Search & Filter Header
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Column(
                  children: [
                    // Search Bar
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppSpacing.roundedMd,
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppSpacing.subtleShadow,
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (val) {
                          ref.read(documentSearchQueryProvider.notifier).state =
                              val;
                        },
                        decoration: InputDecoration(
                          hintText: 'Search documents by title or topic...',
                          hintStyle: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textTertiary,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.textSecondary,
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
                                              documentSearchQueryProvider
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
                        children: ['All', 'Documents', 'Summaries', 'Generated'].map((filter) {
                          final isSelected = selectedFilter == filter;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(filter),
                              selected: isSelected,
                              onSelected: (_) {
                                ref
                                        .read(
                                          selectedDocumentFilterProvider
                                              .notifier,
                                        )
                                        .state =
                                    filter;
                              },
                              selectedColor: AppColors.primary,
                              backgroundColor: AppColors.surface,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textSecondary,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              side: BorderSide(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.border,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: AppSpacing.roundedFull,
                              ),
                              showCheckmark: false,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),

              const Divider(height: 1, color: AppColors.border),

              // Content Body
              Expanded(
                child: docsAsync.when(
                  loading: () => const Center(
                    child: AppLoading(message: 'Loading documents...'),
                  ),
                  error: (err, _) => AppErrorView(
                    message: 'Failed to load documents: $err',
                    onRetry: () =>
                        ref.read(documentsNotifierProvider.notifier).refresh(),
                  ),
                  data: (allDocs) {
                    if (allDocs.isEmpty) {
                      return AppEmptyState(
                        icon: Icons.folder_open_rounded,
                        title: 'No Documents Yet',
                        message:
                            'Upload your first study material to generate summaries and key concepts.',
                        actionLabel: 'Upload Document',
                        onAction: () =>
                            context.pushNamed(RouteNames.uploadDocument),
                      );
                    }

                    if (filteredDocs.isEmpty) {
                      return AppEmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No Matching Documents',
                        message:
                            'Try adjusting your search query or file type filter.',
                        actionLabel: 'Reset Filters',
                        onAction: () {
                          _searchController.clear();
                          ref.read(documentSearchQueryProvider.notifier).state =
                              '';
                          ref
                                  .read(selectedDocumentFilterProvider.notifier)
                                  .state =
                              'All';
                        },
                      );
                    }

                    return RefreshIndicator(
                      onRefresh: () => ref
                          .read(documentsNotifierProvider.notifier)
                          .refresh(),
                      child: ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: filteredDocs.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final doc = filteredDocs[index];
                          return _DocumentListItem(
                            doc: doc,
                            onTap: () {
                              if (doc.status.isProcessing) {
                                context.pushNamed(
                                  RouteNames.documentProcessing,
                                  pathParameters: {'id': doc.id},
                                );
                              } else {
                                context.pushNamed(
                                  RouteNames.documentDetails,
                                  pathParameters: {'id': doc.id},
                                );
                              }
                            },
                            onRename: () => _showRenameDialog(context, doc),
                            onDelete: () => _showDeleteDialog(context, doc),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRenameDialog(BuildContext context, DocumentModel doc) {
    final controller = TextEditingController(text: doc.title);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Rename Document'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Document Title',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newTitle = controller.text.trim();
              if (newTitle.isNotEmpty) {
                ref
                    .read(documentsNotifierProvider.notifier)
                    .renameDocument(doc.id, newTitle);
                Navigator.of(dialogCtx).pop();
                context.showSnackBar('Document renamed successfully.');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(BuildContext context, DocumentModel doc) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Delete Document?'),
        content: Text(
          'Are you sure you want to delete "${doc.title}"? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              ref
                  .read(documentsNotifierProvider.notifier)
                  .deleteDocument(doc.id);
              Navigator.of(dialogCtx).pop();
              context.showSnackBar('Document deleted.');
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _DocumentListItem extends StatelessWidget {
  final DocumentModel doc;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  const _DocumentListItem({
    required this.doc,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          // File Type Icon Box
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: doc.type.backgroundColor,
              borderRadius: AppSpacing.roundedSm,
            ),
            child: Icon(doc.type.icon, color: doc.type.color, size: 26),
          ),
          const SizedBox(width: AppSpacing.md),

          // File Information
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doc.title,
                  style: AppTypography.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${doc.type.label} • ${doc.formattedSize}',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (doc.pageCount != null)
                      Text(
                        '• ${doc.pageCount} pages',
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    Text(
                      '• ${doc.formattedDate}',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: AppSpacing.sm),

          // Status Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: doc.status.color.withValues(alpha: 0.12),
              borderRadius: AppSpacing.roundedFull,
              border: Border.all(
                color: doc.status.color.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              doc.status.label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: doc.status.color,
              ),
            ),
          ),

          // Menu Actions
          PopupMenuButton<String>(
            icon: const Icon(
              Icons.more_vert_rounded,
              color: AppColors.textTertiary,
            ),
            onSelected: (val) {
              if (val == 'rename') onRename();
              if (val == 'delete') onDelete();
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'rename',
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    SizedBox(width: 8),
                    Text('Rename'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.error,
                    ),
                    SizedBox(width: 8),
                    Text('Delete', style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
