import '../models/summary_model.dart';
import '../models/summary_source.dart';

abstract class SummarizerRepository {
  Future<SummaryModel> generateSummary({
    required String documentId,
    required String documentTitle,
    required SummaryType type,
    required SummaryLength length,
    SummarySourceType sourceType = SummarySourceType.document,
    String? rawText,
    StudyDifficulty difficulty = StudyDifficulty.intermediate,
    SummaryScope scope = SummaryScope.wholeDocument,
    List<int>? fileBytes,
    String? fileName,
    String? webUrl,
    List<String>? focusOptions,
    String? focus,
  });

  Future<SummaryModel?> getSummaryForDocument(String documentId);

  Future<List<SummaryModel>> getRecentSummaries();

  Future<void> saveSummary(SummaryModel summary);

  Future<void> toggleSaveSummary(String summaryId);

  Future<void> deleteSummary(String summaryId);
}
