import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'summary_export_service.dart';

Future<SummaryExportResult> exportPlatformFile({
  required String content,
  required String fileName,
  required String mimeType,
  required List<String> allowedExtensions,
}) async {
  try {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);

    final anchor = web.HTMLAnchorElement()
      ..href = url
      ..download = fileName
      ..style.display = 'none';

    web.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    web.URL.revokeObjectURL(url);

    return SummaryExportResult(
      isSuccess: true,
      fileName: fileName,
    );
  } catch (e) {
    return SummaryExportResult(
      errorMessage: 'Failed to download summary file: $e',
    );
  }
}
