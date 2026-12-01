import 'dart:developer' as developer;
import 'summary_export_stub.dart'
    if (dart.library.js_interop) 'summary_export_web.dart' as platform_export;

class SummaryExportResult {
  final bool isSuccess;
  final bool isCancelled;
  final String? fileName;
  final String? filePath;
  final String? errorMessage;

  const SummaryExportResult({
    this.isSuccess = false,
    this.isCancelled = false,
    this.fileName,
    this.filePath,
    this.errorMessage,
  });
}

class SummaryExportService {
  const SummaryExportService();

  /// Exports text content (such as Markdown) to a real downloadable/saveable file.
  Future<SummaryExportResult> exportMarkdown({
    required String content,
    required String fileName,
  }) async {
    try {
      return await platform_export.exportPlatformFile(
        content: content,
        fileName: fileName,
        mimeType: 'text/markdown;charset=utf-8',
        allowedExtensions: const ['md', 'txt'],
      );
    } catch (e, stackTrace) {
      developer.log(
        'SummaryExportService: Failed to export file',
        error: e,
        stackTrace: stackTrace,
        name: 'SummaryExportService',
      );
      return const SummaryExportResult(
        errorMessage: 'Unable to export summary file. Please try again.',
      );
    }
  }
}
