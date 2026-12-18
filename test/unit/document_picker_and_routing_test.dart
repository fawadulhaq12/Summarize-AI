import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/services/document_picker_service.dart';
import 'package:summarizeai/features/documents/domain/models/upload_file_info.dart';

void main() {
  group('DocumentPickerService & UploadFileInfo Tests', () {
    test('Summarizer allowed extensions include pdf, pptx, docx, txt', () {
      expect(
        DocumentPickerService.summarizerExtensions,
        containsAll(['pdf', 'pptx', 'docx', 'txt']),
      );
      expect(DocumentPickerService.summarizerExtensions.length, 4);
    });

    test('Study Planner supports readable modern formats and rejects legacy PPT', () {
      expect(
        DocumentPickerService.studyPlannerExtensions,
        unorderedEquals(['pdf', 'pptx', 'docx', 'txt']),
      );
      expect(UploadFileInfo.fromSelection(name: 'legacy.ppt', sizeBytes: 100,
        allowedExtensions: DocumentPickerService.studyPlannerExtensions).isValid, isFalse);
    });

    test('UploadFileInfo.fromSelection validates allowed extensions correctly', () {
      // Valid PDF
      final pdfInfo = UploadFileInfo.fromSelection(
        name: 'test_doc.pdf',
        sizeBytes: 1024 * 500,
        allowedExtensions: DocumentPickerService.summarizerExtensions,
      );
      expect(pdfInfo.isValid, isTrue);
      expect(pdfInfo.extension, 'pdf');
      expect(pdfInfo.errorMessage, isNull);

      // PPTX should be valid for summarizer
      final pptxForSummary = UploadFileInfo.fromSelection(
        name: 'presentation.pptx',
        sizeBytes: 1024 * 500,
        allowedExtensions: DocumentPickerService.summarizerExtensions,
      );
      expect(pptxForSummary.isValid, isTrue);
      expect(pptxForSummary.extension, 'pptx');

      // Unsupported extension should be invalid
      final invalidForSummary = UploadFileInfo.fromSelection(
        name: 'archive.zip',
        sizeBytes: 1024 * 500,
        allowedExtensions: DocumentPickerService.summarizerExtensions,
      );
      expect(invalidForSummary.isValid, isFalse);
      expect(invalidForSummary.errorMessage, contains('Unsupported file type'));

      // PPTX should be valid for study planner
      final pptxForStudy = UploadFileInfo.fromSelection(
        name: 'presentation.pptx',
        sizeBytes: 1024 * 500,
        allowedExtensions: DocumentPickerService.studyPlannerExtensions,
      );
      expect(pptxForStudy.isValid, isTrue);
      expect(pptxForStudy.extension, 'pptx');
      expect(pptxForStudy.errorMessage, isNull);

      // Oversized file (> 50MB)
      final largeFile = UploadFileInfo.fromSelection(
        name: 'big_file.pdf',
        sizeBytes: 55 * 1024 * 1024,
        allowedExtensions: DocumentPickerService.summarizerExtensions,
      );
      expect(largeFile.isValid, isFalse);
      expect(largeFile.errorMessage, contains('exceeds maximum limit'));

      // Empty file (0 bytes)
      final emptyFile = UploadFileInfo.fromSelection(
        name: 'empty.pdf',
        sizeBytes: 0,
        allowedExtensions: DocumentPickerService.summarizerExtensions,
      );
      expect(emptyFile.isValid, isFalse);
      expect(emptyFile.errorMessage, contains('File is empty'));
    });

    test('DocumentPickerResult defaults and success flag work as expected', () {
      const cancelledResult = DocumentPickerResult(isCancelled: true);
      expect(cancelledResult.isCancelled, isTrue);
      expect(cancelledResult.isSuccess, isFalse);

      const errorResult = DocumentPickerResult(
        userErrorMessage: 'Unable to open the file picker. Please try again.',
      );
      expect(errorResult.isSuccess, isFalse);
      expect(
        errorResult.userErrorMessage,
        'Unable to open the file picker. Please try again.',
      );
    });

    test('UploadFileInfo extracts grounded text and topics from document name', () {
      final info = UploadFileInfo.fromSelection(
        name: 'Clinical_Pharmacology.pdf',
        sizeBytes: 1024 * 300,
        allowedExtensions: DocumentPickerService.summarizerExtensions,
      );

      expect(info.isValid, isTrue);
      expect(info.extractedText, isNotNull);
      expect(info.extractedText, contains('Clinical Pharmacology'));
      expect(info.extractedTopics.isNotEmpty, isTrue);
      expect(info.extractedTopics.first, contains('Clinical Pharmacology'));
    });

    test('UploadFileInfo extracts plain text content from .txt UTF-8 bytes', () {
      const sampleText = 'Photosynthesis converts light energy into chemical energy.';
      final bytes = Uint8List.fromList(sampleText.codeUnits);
      final info = UploadFileInfo.fromSelection(
        name: 'biology_notes.txt',
        sizeBytes: bytes.length,
        bytes: bytes,
        allowedExtensions: DocumentPickerService.summarizerExtensions,
      );

      expect(info.isValid, isTrue);
      expect(info.extractedText, sampleText);
    });
  });
}
