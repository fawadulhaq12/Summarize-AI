import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/models/document_model.dart';
import '../../domain/models/upload_file_info.dart';
import '../../domain/repositories/documents_repository.dart';

class ApiDocumentsRepository implements DocumentsRepository {
  ApiDocumentsRepository(this._client, {required this.owner});
  final DioClient _client;
  final String? owner;
  static const _path = '/documents';
  CancelToken? _uploadToken;

  void _requireOwner() {
    if (owner == null) throw StateError('Sign in to access your documents.');
  }

  DocumentModel _decode(Map<String, dynamic> row) {
    final title = row['title'] as String;
    final kind = (row['type'] as String? ?? '').toLowerCase();
    final extension = kind == 'document' ? title.split('.').last.toLowerCase() : kind;
    final type = DocumentType.values.firstWhere((type) => type.name == extension, orElse: () => DocumentType.txt);
    return DocumentModel(
      id: row['id'] as String,
      title: title,
      type: type,
      sizeBytes: (row['size_bytes'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      dateAvailable: row['created_at'] != null,
      actualFormat: DocumentType.values.any((type) => type.name == extension) ? null : switch (kind) {'url' => 'Web page', 'pasted_text' => 'Pasted text', _ => 'Format unavailable'},
      sourceOnly: row['source_only'] == true,
      materials: [for (final item in (row['materials'] as List? ?? [])) SavedLearningMaterial(id: item['id'] as String, title: item['title'] as String, mode: item['mode'] as String, planId: item['plan_id'] as String?, at: DateTime.tryParse(item['at'] as String? ?? '')?.toLocal())],
      status: DocumentStatus.values.firstWhere((status) => status.name == row['status'], orElse: () => DocumentStatus.failed),
      extractedText: row['extracted_text'] as String?,
      summaryId: row['summary_id'] as String?,
      isDemo: false,
    );
  }

  @override
  Future<List<DocumentModel>> getDocuments() async {
    if (owner == null) return [];
    final response = await _client.dio.get(_path);
    return (response.data as List).map((row) => _decode(Map<String, dynamic>.from(row as Map))).toList();
  }

  @override
  Future<DocumentModel?> getDocumentById(String id) async {
    _requireOwner();
    try {
      final response = await _client.dio.get('$_path/$id');
      return _decode(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<DocumentModel> uploadDocument(UploadFileInfo file) async {
    _requireOwner();
    final bytes = file.bytes;
    if (!file.isValid || bytes == null || bytes.isEmpty) throw StateError('Choose a readable document to upload.');
    final token = CancelToken();
    _uploadToken = token;
    try {
      final response = await _client.dio.post(_path,
        data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: file.name)}),
        cancelToken: token,
        options: Options(sendTimeout: const Duration(seconds: 90), receiveTimeout: const Duration(seconds: 90)));
      return _decode(Map<String, dynamic>.from(response.data as Map));
    } finally {
      if (identical(_uploadToken, token)) _uploadToken = null;
    }
  }

  void cancelUpload() => _uploadToken?.cancel();

  @override
  Stream<DocumentStatus> processDocumentStream(String documentId) async* {
    final document = await getDocumentById(documentId);
    if (document == null) throw StateError('Document not found.');
    yield document.status;
  }

  @override
  Future<void> retryProcessing(String documentId) async {
    final document = await getDocumentById(documentId);
    if (document?.status != DocumentStatus.ready) throw StateError('Upload the original file again to retry processing.');
  }

  @override
  Future<void> cancelProcessing(String documentId) async {
    // Upload extraction completes before a document enters the library.
    final document = await getDocumentById(documentId);
    if (document?.status != DocumentStatus.ready) throw StateError('There is no active document upload to cancel.');
  }

  @override
  Future<void> renameDocument(String id, String newTitle) async {
    _requireOwner();
    await _client.dio.patch('$_path/$id', data: {'title': newTitle.trim()});
  }

  @override
  Future<void> deleteDocument(String id) async {
    _requireOwner();
    await _client.dio.delete('$_path/$id');
  }

  Future<Map<String, dynamic>> deletionPreview(List<String>? ids) async {
    _requireOwner();
    final response = await _client.dio.post('$_path/deletion-preview', data: {'document_ids': ids});
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> deleteConfirmed(List<String>? ids, Map<String, dynamic> expected) async {
    _requireOwner();
    if (expected['owner'] != owner) throw StateError('The account changed. Review the Library again.');
    await _client.dio.post('$_path/delete-confirmed', data: {'document_ids': ids, 'expected': expected});
  }
}
