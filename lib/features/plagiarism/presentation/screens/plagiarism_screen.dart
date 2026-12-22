import '../../../../core/widgets/app_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/services/summary_export_service.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

final _similarityProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>((ref, documentId) async {
      ref.watch(authNotifierProvider.select((auth) => auth.valueOrNull?.id));
      final response = await ref
          .watch(dioClientProvider)
          .dio
          .get('/documents/$documentId/similarity');
      return Map<String, dynamic>.from(response.data as Map);
    });

class PlagiarismScreen extends ConsumerWidget {
  const PlagiarismScreen({super.key, this.documentId});
  final String? documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = documentId;
    final result = id == null ? null : ref.watch(_similarityProvider(id));
    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Plagiarism Report',
        fallbackRouteName: RouteNames.home,
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Export report',
            onPressed: result?.valueOrNull == null
                ? null
                : () => _export(context, result!.valueOrNull!),
          ),
        ],
      ),
      body: result == null
          ? const Center(
              child: Text('Choose a document from your Library to compare.'),
            )
          : result.when(
              loading: () => const AppLoading(
                message: 'Comparing your library documents…',
              ),
              error: (_, __) => AppErrorView(
                message: 'Could not compare the document. Please try again.',
                onRetry: () => ref.invalidate(_similarityProvider(id!)),
              ),
              data: (report) => _report(context, report),
            ),
    );
  }

  Widget _report(BuildContext context, Map<String, dynamic> report) {
    final percentage = (report['percentage'] as num).toDouble();
    final matches = (report['matches'] as List).cast<Map>();
    final colors = AppColors.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Icon(
                  Icons.description_outlined,
                  color: colors.primaryAccent,
                  size: 28,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    report['title'] as String,
                    style: AppTypography.of(context).titleSmall,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: CircularProgressIndicator(
                        value: percentage / 100,
                        strokeWidth: 12,
                        backgroundColor: colors.surfaceSubtle,
                        color: colors.primaryAccent,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${percentage.toStringAsFixed(1)}%',
                          style: AppTypography.of(context).headlineMedium,
                        ),
                        const Text('Text overlap'),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Compared with ${report['compared_documents']} other documents in your library.',
                  textAlign: TextAlign.center,
                  style: AppTypography.of(context).bodyMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Comparison uses matching five-word sequences. It cannot establish originality or check external sources.',
                  textAlign: TextAlign.center,
                  style: AppTypography.of(context).bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Matched Sources',
                  style: AppTypography.of(context).titleMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                if (matches.isEmpty)
                  const Text(
                    'No matching passages were found in the compared library documents.',
                  ),
                for (final match in matches)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(match['title'] as String),
                    subtitle: Text(
                      '${match['matched_sequences']} matching sequences',
                    ),
                    trailing: Text('${match['percentage']}%'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Export Report',
            onPressed: () => _export(context, report),
          ),
        ],
      ),
    );
  }

  Future<void> _export(
    BuildContext context,
    Map<String, dynamic> report,
  ) async {
    final content = StringBuffer(
      '${report['title']}\nLibrary text overlap: ${report['percentage']}%\nCompared documents: ${report['compared_documents']}\nExternal sources were not searched.\n',
    );
    for (final match in report['matches'] as List) {
      content.writeln('${match['title']}: ${match['percentage']}%');
    }
    final result = await const SummaryExportService().exportText(
      content: content.toString(),
      fileName: 'document-similarity.txt',
    );
    if (context.mounted && !result.isCancelled) {
      ScaffoldMessenger.of(context).showFeedback(
        result.isSuccess ? 'Report saved.' : 'Could not save report.',
        tone: result.isSuccess ? FeedbackTone.success : FeedbackTone.error,
      );
    }
  }
}
