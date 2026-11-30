import 'dart:developer' as developer;
import '../../features/documents/domain/models/upload_file_info.dart';
import 'document_picker_stub.dart'
    if (dart.library.js_interop) 'document_picker_web.dart' as platform_picker;

class DocumentPickerResult {
  final UploadFileInfo? file;
  final bool isCancelled;
  final String? userErrorMessage;

  const DocumentPickerResult({
    this.file,
    this.isCancelled = false,
    this.userErrorMessage,
  });

  bool get isSuccess => file != null && userErrorMessage == null;
}

class DocumentPickerService {
  DocumentPickerService._();

  static const List<String> summarizerExtensions = ['pdf', 'pptx', 'docx', 'txt'];
  static const List<String> studyPlannerExtensions = [
    'pdf',
    'ppt',
    'pptx',
    'docx',
    'txt',
  ];

  /// Initialize platform picker plugins where applicable (e.g. Flutter Web).
  static void initialize() {
    try {
      platform_picker.initPlatformPicker();
    } catch (e) {
      developer.log(
        'DocumentPickerService.initialize error: $e',
        name: 'DocumentPickerService',
      );
    }
  }

  /// Opens the system file picker for documents across Web, Android, iOS, and Desktop.
  /// Seamlessly delegates to native file picker or browser HTML file dialog fallback.
  /// Returns [DocumentPickerResult] with the selected file, cancellation flag,
  /// or a clean user-facing error message.
  static Future<DocumentPickerResult> pickDocument({
    List<String> allowedExtensions = summarizerExtensions,
    bool withData = true,
  }) async {
    try {
      final sanitizedExtensions = allowedExtensions
          .map((e) => e.replaceAll('.', '').trim().toLowerCase())
          .toSet()
          .toList();

      return await platform_picker.pickPlatformDocument(
        allowedExtensions: sanitizedExtensions,
        withData: withData,
      );
    } catch (e, stackTrace) {
      developer.log(
        'DocumentPickerService: Error opening system file picker',
        error: e,
        stackTrace: stackTrace,
        name: 'DocumentPickerService',
      );

      return const DocumentPickerResult(
        userErrorMessage: 'Unable to open files. Please try again.',
      );
    }
  }
}
