import 'package:file_picker/file_picker.dart';
import '../../features/documents/domain/models/upload_file_info.dart';
import 'document_picker_service.dart';

void initPlatformPicker() {
  // No-op on native platforms
}

Future<DocumentPickerResult> pickPlatformDocument({
  required List<String> allowedExtensions,
  required bool withData,
}) async {
  try {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
      withData: withData,
    );

    if (result == null || result.files.isEmpty) {
      return const DocumentPickerResult(isCancelled: true);
    }

    final platformFile = result.files.first;
    final uploadInfo = UploadFileInfo.fromSelection(
      name: platformFile.name,
      sizeBytes: platformFile.size,
      path: platformFile.path,
      bytes: platformFile.bytes,
      allowedExtensions: allowedExtensions,
    );

    return DocumentPickerResult(file: uploadInfo);
  } catch (e) {
    return const DocumentPickerResult(
      userErrorMessage: 'Unable to open files. Please try again.',
    );
  }
}
