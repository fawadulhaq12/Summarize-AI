import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'summary_export_service.dart';

Future<SummaryExportResult> exportPlatformFile({
  required String content,
  required String fileName,
  required String mimeType,
  required List<String> allowedExtensions,
}) async {
  try {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final savedPath = await FilePicker.saveFile(
      dialogTitle: 'Save Summary',
      fileName: fileName,
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      bytes: bytes,
    );

    if (savedPath == null || savedPath.trim().isEmpty) {
      return const SummaryExportResult(isCancelled: true);
    }

    return SummaryExportResult(
      isSuccess: true,
      fileName: fileName,
      filePath: savedPath,
    );
  } catch (e) {
    return SummaryExportResult(
      errorMessage: 'Failed to save file: $e',
    );
  }
}
