import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/documents/data/repositories/mock_documents_repository.dart';
import 'package:summarizeai/features/documents/domain/models/document_model.dart';
import 'package:summarizeai/features/documents/domain/models/upload_file_info.dart';

void main() {
  group('Document Model & Repository Tests', () {
    late MockDocumentsRepository repository;

    setUp(() {
      repository = MockDocumentsRepository();
    });

    test('1. Document list loads with initial mock items', () async {
      final docs = await repository.getDocuments();
      expect(docs.isNotEmpty, true);
      expect(docs.any((d) => d.type == DocumentType.pdf), true);
      expect(docs.any((d) => d.type == DocumentType.docx), true);
      expect(docs.any((d) => d.type == DocumentType.txt), true);
    });

    test('2. File selection validation: rejects unsupported extensions', () {
      final invalidFile = UploadFileInfo.fromSelection(
        name: 'unsupported_file.exe',
        sizeBytes: 1024 * 1024,
      );

      expect(invalidFile.isValidType, false);
      expect(invalidFile.isValid, false);
      expect(invalidFile.errorMessage, contains('Unsupported file type'));
    });

    test('3. File selection validation: rejects files > 50MB', () {
      final oversizedFile = UploadFileInfo.fromSelection(
        name: 'huge_document.pdf',
        sizeBytes: 60 * 1024 * 1024, // 60 MB
      );

      expect(oversizedFile.isValidType, true);
      expect(oversizedFile.isValidSize, false);
      expect(oversizedFile.isValid, false);
      expect(oversizedFile.errorMessage, contains('50 MB'));
    });

    test(
      '4. File selection validation: accepts valid PDF, DOCX, and TXT files',
      () {
        final pdf = UploadFileInfo.fromSelection(
          name: 'test.pdf',
          sizeBytes: 5000,
        );
        final docx = UploadFileInfo.fromSelection(
          name: 'test.docx',
          sizeBytes: 8000,
        );
        final txt = UploadFileInfo.fromSelection(
          name: 'test.txt',
          sizeBytes: 2000,
        );

        expect(pdf.isValid, true);
        expect(docx.isValid, true);
        expect(txt.isValid, true);
        expect(pdf.errorMessage, isNull);
      },
    );

    test(
      '5. Upload document adds new document to repository as active user document',
      () async {
        final validFile = UploadFileInfo.fromSelection(
          name: 'User Study Guide.pdf',
          sizeBytes: 1500000,
          bytes: Uint8List.fromList([1, 2, 3]),
        );

        final uploaded = await repository.uploadDocument(validFile);
        expect(uploaded.title, 'User Study Guide.pdf');
        expect(uploaded.isDemo, false);

        final allDocs = await repository.getDocuments();
        expect(allDocs.any((d) => d.id == uploaded.id), true);
      },
    );

    test('6. Document rename and delete updates state correctly', () async {
      final docs = await repository.getDocuments();
      final firstDoc = docs.first;

      await repository.renameDocument(firstDoc.id, 'Renamed Title.pdf');
      final renamedDoc = await repository.getDocumentById(firstDoc.id);
      expect(renamedDoc?.title, 'Renamed Title.pdf');

      await repository.deleteDocument(firstDoc.id);
      final deletedDoc = await repository.getDocumentById(firstDoc.id);
      expect(deletedDoc, isNull);
    });

    test('7. Document stream processes through stages to ready', () async {
      final docs = await repository.getDocuments();
      final testDocId = docs.first.id;

      final states = <DocumentStatus>[];
      final stream = repository.processDocumentStream(testDocId);

      final sub = stream.listen((status) {
        states.add(status);
      });

      await Future.delayed(const Duration(milliseconds: 4500));
      await sub.cancel();

      expect(states.contains(DocumentStatus.uploading), true);
      expect(states.contains(DocumentStatus.extracting), true);
      expect(states.contains(DocumentStatus.indexing), true);
      expect(states.contains(DocumentStatus.ready), true);
    });
  });
}
