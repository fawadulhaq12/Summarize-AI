import 'dart:developer' as developer;
import 'package:file_picker/file_picker.dart';
import '../../features/documents/domain/models/upload_file_info.dart';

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

  static const List<String> summarizerExtensions = ['pdf', 'docx', 'txt'];
  static const List<String> studyPlannerExtensions = [
    'pdf',
    'ppt',
    'pptx',
    'docx',
    'txt',
  ];

  /// Opens the native system file picker for documents.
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

      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: sanitizedExtensions,
        withData: withData,
      );

      if (result == null || result.files.isEmpty) {
        // User cancelled the picker
        return const DocumentPickerResult(isCancelled: true);
      }

      final platformFile = result.files.first;
      final uploadInfo = UploadFileInfo.fromSelection(
        name: platformFile.name,
        sizeBytes: platformFile.size,
        path: platformFile.path,
        bytes: platformFile.bytes,
        allowedExtensions: sanitizedExtensions,
      );

      return DocumentPickerResult(file: uploadInfo);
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
