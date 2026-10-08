import 'dart:typed_data';

class UploadFileInfo {
  final String name;
  final int sizeBytes;
  final String extension;
  final Uint8List? bytes;
  final String? path;
  final bool isValidType;
  final bool isValidSize;
  final String? errorMessage;

  const UploadFileInfo({
    required this.name,
    required this.sizeBytes,
    required this.extension,
    this.bytes,
    this.path,
    required this.isValidType,
    required this.isValidSize,
    this.errorMessage,
  });

  bool get isValid => isValidType && isValidSize && errorMessage == null;

  String get formattedSize {
    if (sizeBytes < 1024) {
      return '$sizeBytes B';
    } else if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    } else {
      return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
  }

  static const int maxFileSizeBytes = 50 * 1024 * 1024; // 50MB
  static const List<String> allowedExtensions = ['pdf', 'docx', 'txt'];

  factory UploadFileInfo.fromSelection({
    required String name,
    required int sizeBytes,
    String? path,
    Uint8List? bytes,
  }) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    final isValidType = allowedExtensions.contains(ext);
    final isValidSize = sizeBytes <= maxFileSizeBytes && sizeBytes > 0;

    String? error;
    if (!isValidType) {
      error =
          'Unsupported file type (.${ext.isEmpty ? 'unknown' : ext}). Please select a PDF, DOCX, or TXT file.';
    } else if (!isValidSize) {
      if (sizeBytes <= 0) {
        error = 'File is empty (0 bytes). Please select a valid document.';
      } else {
        error = 'File exceeds maximum limit of 50 MB.';
      }
    }

    return UploadFileInfo(
      name: name,
      sizeBytes: sizeBytes,
      extension: ext,
      path: path,
      bytes: bytes,
      isValidType: isValidType,
      isValidSize: isValidSize,
      errorMessage: error,
    );
  }
}
