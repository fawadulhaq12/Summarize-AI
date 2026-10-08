import '../models/document_model.dart';
import '../models/upload_file_info.dart';

abstract class DocumentsRepository {
  Future<List<DocumentModel>> getDocuments();
  Future<DocumentModel?> getDocumentById(String id);
  Future<DocumentModel> uploadDocument(UploadFileInfo file);
  Stream<DocumentStatus> processDocumentStream(String documentId);
  Future<void> retryProcessing(String documentId);
  Future<void> cancelProcessing(String documentId);
  Future<void> renameDocument(String id, String newTitle);
  Future<void> deleteDocument(String id);
}
