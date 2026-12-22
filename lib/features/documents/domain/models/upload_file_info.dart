import 'dart:convert';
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
  final String? extractedText;
  final List<String> extractedTopics;

  const UploadFileInfo({
    required this.name,
    required this.sizeBytes,
    required this.extension,
    this.bytes,
    this.path,
    required this.isValidType,
    required this.isValidSize,
    this.errorMessage,
    this.extractedText,
    this.extractedTopics = const [],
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
  static const List<String> allowedExtensions = ['pdf', 'pptx', 'docx', 'txt'];

  UploadFileInfo copyWith({
    String? name,
    int? sizeBytes,
    String? extension,
    Uint8List? bytes,
    String? path,
    bool? isValidType,
    bool? isValidSize,
    String? errorMessage,
    String? extractedText,
    List<String>? extractedTopics,
  }) {
    return UploadFileInfo(
      name: name ?? this.name,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      extension: extension ?? this.extension,
      bytes: bytes ?? this.bytes,
      path: path ?? this.path,
      isValidType: isValidType ?? this.isValidType,
      isValidSize: isValidSize ?? this.isValidSize,
      errorMessage: errorMessage ?? this.errorMessage,
      extractedText: extractedText ?? this.extractedText,
      extractedTopics: extractedTopics ?? this.extractedTopics,
    );
  }

  factory UploadFileInfo.fromSelection({
    required String name,
    required int sizeBytes,
    String? path,
    Uint8List? bytes,
    List<String>? allowedExtensions,
  }) {
    final validExts = allowedExtensions ?? UploadFileInfo.allowedExtensions;
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    final isValidType = validExts.contains(ext);
    final isValidSize = sizeBytes <= maxFileSizeBytes && sizeBytes > 0;

    String? error;
    if (!isValidType) {
      error =
          'Unsupported file type (.${ext.isEmpty ? 'unknown' : ext}). Please select a ${validExts.map((e) => e.toUpperCase()).join(', ')} file.';
    } else if (!isValidSize) {
      if (sizeBytes <= 0) {
        error = 'File is empty (0 bytes). Please select a valid document.';
      } else {
        error = 'File exceeds maximum limit of 50 MB.';
      }
    }

    // Binary documents are extracted once by the backend. A local byte scan
    // blocks the UI and cannot reliably read structured formats.
    String? extracted;
    if (isValidType && isValidSize && ext == 'txt' && bytes != null) {
      final decoded = utf8.decode(bytes, allowMalformed: true).trim();
      if (decoded.isNotEmpty) extracted = decoded;
    }

    final topics = _deriveTopics(name);

    return UploadFileInfo(
      name: name,
      sizeBytes: sizeBytes,
      extension: ext,
      path: path,
      bytes: bytes,
      isValidType: isValidType,
      isValidSize: isValidSize,
      errorMessage: error,
      extractedText: extracted,
      extractedTopics: topics,
    );
  }

  static List<String> _deriveTopics(String name) {
    final cleanBaseName = name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
    final subject = cleanBaseName
        .replaceAll(RegExp(r'[-_]'), ' ')
        .split(RegExp(r'\s+'))
        .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
        .join(' ');

    return [
      '$subject Foundations',
      'Mechanisms of $subject',
      'Applications & Insights in $subject',
      'High-Yield Exam: $subject',
    ];
  }
}
