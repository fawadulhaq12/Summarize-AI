import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/document_model.dart';
import '../providers/documents_provider.dart';

class DocumentPreviewScreen extends ConsumerStatefulWidget {
  final String documentId;

  const DocumentPreviewScreen({super.key, required this.documentId});

  @override
  ConsumerState<DocumentPreviewScreen> createState() =>
      _DocumentPreviewScreenState();
}

class _DocumentPreviewScreenState extends ConsumerState<DocumentPreviewScreen> {
  final TransformationController _transformController =
      TransformationController();
  int _currentPage = 1;
  double _zoomScale = 1.0;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Simulate initial document rendering
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    });
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _zoomIn() {
    setState(() {
      _zoomScale = (_zoomScale + 0.25).clamp(0.5, 3.0);
      _transformController.value = Matrix4.diagonal3Values(
        _zoomScale,
        _zoomScale,
        1.0,
      );
    });
  }

  void _zoomOut() {
    setState(() {
      _zoomScale = (_zoomScale - 0.25).clamp(0.5, 3.0);
      _transformController.value = Matrix4.diagonal3Values(
        _zoomScale,
        _zoomScale,
        1.0,
      );
    });
  }

  void _resetZoom() {
    setState(() {
      _zoomScale = 1.0;
      _transformController.value = Matrix4.identity();
    });
  }

  void _previousPage() {
    if (_currentPage > 1) {
      setState(() => _currentPage--);
    }
  }

  void _nextPage(int totalPages) {
    if (_currentPage < totalPages) {
      setState(() => _currentPage++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final docAsync = ref.watch(documentDetailsProvider(widget.documentId));

    return docAsync.when(
      loading: () => const AppScaffold(
        body: Center(child: AppLoading(message: 'Loading preview...')),
      ),
      error: (err, _) => AppScaffold(
        appBar: const AppTransparentAppBar(
          title: 'Preview Error',
          fallbackRouteName: RouteNames.documents,
        ),
        body: Center(child: Text('Error: $err')),
      ),
      data: (doc) {
        if (doc == null) {
          return const AppScaffold(
            body: Center(child: Text('Document not found')),
          );
        }

        final totalPages = doc.pageCount ?? 1;

        return AppScaffold(
          appBar: AppTransparentAppBar(
            title: doc.title,
            fallbackRouteName: RouteNames.documents,
            actions: [
              IconButton(
                icon: const Icon(Icons.info_outline_rounded),
                tooltip: 'Document Info',
                onPressed: () => _showDocumentInfo(context, doc),
              ),
              IconButton(
                icon: const Icon(Icons.zoom_in_rounded),
                tooltip: 'Zoom In',
                onPressed: _zoomIn,
              ),
              IconButton(
                icon: const Icon(Icons.zoom_out_rounded),
                tooltip: 'Zoom Out',
                onPressed: _zoomOut,
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded),
                tooltip: 'Reset Zoom',
                onPressed: _resetZoom,
              ),
            ],
          ),
          bottomNavigationBar: doc.type == DocumentType.pdf
              ? Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.of(context).surface,
                    border: Border(
                      top: BorderSide(color: AppColors.of(context).border),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_rounded,
                          size: 18,
                        ),
                        onPressed: _currentPage > 1 ? _previousPage : null,
                        tooltip: 'Previous Page',
                      ),
                      Text(
                        'Page $_currentPage of $totalPages  •  ${(_zoomScale * 100).toInt()}%',
                        style: AppTypography.of(context).titleSmall!.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.of(context).textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 18,
                        ),
                        onPressed: _currentPage < totalPages
                            ? () => _nextPage(totalPages)
                            : null,
                        tooltip: 'Next Page',
                      ),
                    ],
                  ),
                )
              : null,
          body: _isLoading
              ? const Center(child: AppLoading(message: 'Rendering pages...'))
              : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.of(context).error,
                        size: 48,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        _error!,
                        style: AppTypography.of(context).titleSmall!,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      ElevatedButton(
                        onPressed: () => setState(() => _error = null),
                        child: const Text('Retry Preview'),
                      ),
                    ],
                  ),
                )
              : _buildPreviewContent(doc, totalPages),
        );
      },
    );
  }

  Widget _buildPreviewContent(DocumentModel doc, int totalPages) {
    if (doc.type == DocumentType.docx || doc.type == DocumentType.pptx) {
      return _buildDocxExtractedPreview(doc);
    } else if (doc.type == DocumentType.txt) {
      return _buildTxtSelectablePreview(doc);
    } else {
      return _buildPdfInteractivePreview(doc, totalPages);
    }
  }

  Widget _buildPdfInteractivePreview(DocumentModel doc, int totalPages) {
    return Container(
      color: const Color(0xFF525659), // Authentic PDF viewer canvas background
      child: Center(
        child: InteractiveViewer(
          transformationController: _transformController,
          minScale: 0.5,
          maxScale: 3.5,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Center(
              child: Container(
                width: 620,
                constraints: const BoxConstraints(minHeight: 840),
                padding: const EdgeInsets.all(AppSpacing.xxl),
                decoration: BoxDecoration(
                  color: AppColors.of(context).surface,
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // PDF Header Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          doc.title,
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Page $_currentPage',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: Colors.black12),

                    // Document Content
                    SelectableText(
                      doc.extractedText ??
                          'No text available on page $_currentPage.',
                      style: AppTypography.of(context).bodyMedium!.copyWith(
                        color: AppColors.of(
                          context,
                        ).foreground(const Color(0xFF1F2937)),
                        height: 1.6,
                        fontFamily: 'Inter',
                      ),
                    ),

                    const SizedBox(height: 32),
                    const Divider(height: 24, color: Colors.black12),
                    Center(
                      child: Text(
                        'Summarize AI Study Engine  •  Page $_currentPage of $totalPages',
                        style: AppTypography.of(context).bodySmall!.copyWith(
                          color: Colors.grey.shade500,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocxExtractedPreview(DocumentModel doc) {
    return Column(
      children: [
        // Notice banner clearly explaining DOCX extraction
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          color: AppColors.of(context).tintedSurface(const Color(0xFFEFF6FF)),
          child: Row(
            children: [
              Icon(
                Icons.description_outlined,
                color: AppColors.of(context).primaryAccent,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Extracted Document Text Preview (DOCX direct layout converted to formatted stream)',
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    color: AppColors.of(context).primaryDarkAccent,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: BoxDecoration(
                    color: AppColors.of(context).surface,
                    borderRadius: AppSpacing.roundedMd,
                    border: Border.all(color: AppColors.of(context).border),
                    boxShadow: AppSpacing.subtleShadow,
                  ),
                  child: SelectableText(
                    doc.extractedText ?? 'No text extracted from document.',
                    style: AppTypography.of(context).bodyMedium!.copyWith(
                      color: AppColors.of(context).textPrimary,
                      height: 1.65,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTxtSelectablePreview(DocumentModel doc) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.of(context).surface,
              borderRadius: AppSpacing.roundedMd,
              border: Border.all(color: AppColors.of(context).border),
            ),
            child: SelectableText(
              doc.extractedText ?? 'No plain text found.',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
                height: 1.5,
                color: AppColors.of(context).textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showDocumentInfo(BuildContext context, DocumentModel doc) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.of(context).border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Document Information',
              style: AppTypography.of(
                context,
              ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.md),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.title_rounded,
                color: AppColors.of(context).primaryAccent,
              ),
              title: const Text('Title'),
              subtitle: Text(doc.title),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.category_rounded,
                color: AppColors.of(context).primaryAccent,
              ),
              title: const Text('File Format'),
              subtitle: Text(doc.type.label),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.data_usage_rounded,
                color: AppColors.of(context).primaryAccent,
              ),
              title: const Text('File Size'),
              subtitle: Text(doc.formattedSize),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.auto_stories_rounded,
                color: AppColors.of(context).primaryAccent,
              ),
              title: const Text('Total Pages'),
              subtitle: Text('${doc.pageCount ?? 1} pages'),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      ),
    );
  }
}
