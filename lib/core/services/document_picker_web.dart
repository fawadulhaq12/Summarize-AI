import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:web/web.dart' as web;
import '../../features/documents/domain/models/upload_file_info.dart';
import 'document_picker_service.dart';

void initPlatformPicker() {
  // Web initialization hooks if needed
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
  } catch (_) {
    // If FilePicker plugin throws MissingPluginException or any web channel issue,
    // seamlessly fall back to the browser native HTML file input element
    return _pickViaHtmlInput(allowedExtensions: allowedExtensions);
  }
}

Future<DocumentPickerResult> _pickViaHtmlInput({
  required List<String> allowedExtensions,
}) async {
  final completer = Completer<DocumentPickerResult>();
  final accept = allowedExtensions.map((e) => '.$e').join(',');

  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept
    ..style.display = 'none';

  web.document.body?.append(input);

  var isCompleted = false;

  void cleanUp() {
    input.remove();
  }

  void onChange(web.Event e) {
    if (isCompleted) return;
    isCompleted = true;

    final files = input.files;
    if (files == null || files.length == 0) {
      cleanUp();
      completer.complete(const DocumentPickerResult(isCancelled: true));
      return;
    }

    final file = files.item(0);
    if (file == null) {
      cleanUp();
      completer.complete(const DocumentPickerResult(isCancelled: true));
      return;
    }

    final reader = web.FileReader();

    void onLoad(web.Event _) {
      final result = reader.result;
      Uint8List? bytes;
      if (result != null && result.isA<JSArrayBuffer>()) {
        bytes = (result as JSArrayBuffer).toDart.asUint8List();
      }

      final uploadInfo = UploadFileInfo.fromSelection(
        name: file.name,
        sizeBytes: file.size,
        path: file.name,
        bytes: bytes,
        allowedExtensions: allowedExtensions,
      );

      cleanUp();
      completer.complete(DocumentPickerResult(file: uploadInfo));
    }

    void onError(web.Event _) {
      cleanUp();
      completer.complete(
        const DocumentPickerResult(
          userErrorMessage: 'Unable to read selected file. Please try again.',
        ),
      );
    }

    reader.addEventListener('load', onLoad.toJS);
    reader.addEventListener('error', onError.toJS);
    reader.readAsArrayBuffer(file);
  }

  void onCancel(web.Event _) {
    if (isCompleted) return;
    isCompleted = true;
    cleanUp();
    completer.complete(const DocumentPickerResult(isCancelled: true));
  }

  input.addEventListener('change', onChange.toJS);
  input.addEventListener('cancel', onCancel.toJS);

  // Focus listener fallback for browsers that do not trigger 'cancel' event
  void onWindowFocus(web.Event _) {
    web.window.removeEventListener('focus', onWindowFocus.toJS);
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!isCompleted) {
        isCompleted = true;
        cleanUp();
        completer.complete(const DocumentPickerResult(isCancelled: true));
      }
    });
  }

  web.window.addEventListener('focus', onWindowFocus.toJS);

  input.click();
  return completer.future;
}
