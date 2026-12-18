import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../../../core/services/summary_export_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/repositories/summarizer_repository_impl.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../../domain/repositories/summarizer_repository.dart';

final summaryExportServiceProvider = Provider<SummaryExportService>((ref) {
  return const SummaryExportService();
});

final summarizerRepositoryProvider = Provider<CurriculumOrSummarizerRepo>((
  ref,
) {
  final dioClient = ref.watch(dioClientProvider);
  return SummarizerRepositoryImpl(dioClient);
});

typedef CurriculumOrSummarizerRepo = SummarizerRepository;

/// Current active summary source being configured or generated
final currentSummarySourceProvider = StateProvider<SummarySource?>(
  (ref) => null,
);

/// Registry mapping source ID to SummarySource (supports web refreshes & back navigation)
final summarySourceRegistryProvider =
    StateNotifierProvider<
      SummarySourceRegistryNotifier,
      Map<String, SummarySource>
    >((ref) => SummarySourceRegistryNotifier());

class SummarySourceRegistryNotifier
    extends StateNotifier<Map<String, SummarySource>> {
  SummarySourceRegistryNotifier() : super({});

  void register(SummarySource source, {String? summaryId}) {
    state = {...state, source.id: source, if (summaryId != null) summaryId: source};
  }

  SummarySource? getSource(String id) => state[id];
}

final selectedSummaryTypeProvider = StateProvider<SummaryType>(
  (ref) => SummaryType.detailedSummary,
);

final selectedSummaryLengthProvider = StateProvider<SummaryLength>(
  (ref) => SummaryLength.medium,
);

final selectedStudyDifficultyProvider = StateProvider<StudyDifficulty>(
  (ref) => StudyDifficulty.intermediate,
);

final selectedSummaryScopeProvider = StateProvider<SummaryScope>(
  (ref) => SummaryScope.wholeDocument,
);

final extractKeyConceptsProvider = StateProvider<bool>((ref) => false);
final extractFormulasProvider = StateProvider<bool>((ref) => false);
final extractExamPointsProvider = StateProvider<bool>((ref) => false);
final extractSimpleExplanationProvider = StateProvider<bool>((ref) => false);
final extractStepByStepExplanationProvider = StateProvider<bool>((ref) => false);
final autoGenerateFlashcardsNotificationProvider = StateProvider<bool>(
  (ref) => false,
);

class SummaryGenerationState {
  final bool isLoading;
  final bool isSaving;
  final SummaryModel? summary;
  final String? error;

  const SummaryGenerationState({
    this.isLoading = false,
    this.isSaving = false,
    this.summary,
    this.error,
  });

  SummaryGenerationState copyWith({
    bool? isLoading,
    bool? isSaving,
    SummaryModel? summary,
    String? error,
  }) {
    return SummaryGenerationState(
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      summary: summary ?? this.summary,
      error: error,
    );
  }
}

class SummaryGenerationNotifier extends StateNotifier<SummaryGenerationState> {
  final Ref _ref;

  SummaryGenerationNotifier(this._ref) : super(const SummaryGenerationState());

  void setSummary(SummaryModel summary) {
    state = state.copyWith(isLoading: false, summary: summary, error: null);
  }

  Future<SummaryModel?> generate({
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
  }) async {
    if (state.isLoading) return null;
    state = state.copyWith(isLoading: true, error: null);

    try {
      final repo = _ref.read(summarizerRepositoryProvider);
      final result = await repo.generateSummary(
        documentId: documentId,
        documentTitle: documentTitle,
        type: type,
        length: length,
        sourceType: sourceType,
        rawText: rawText,
        difficulty: difficulty,
        scope: scope,
        fileBytes: fileBytes,
        fileName: fileName,
        webUrl: webUrl,
        focusOptions: focusOptions,
        focus: focus,
      );

      state = state.copyWith(isLoading: false, summary: result);
      _ref.invalidate(recentSummariesProvider);
      _ref.invalidate(documentsNotifierProvider);
      _ref.invalidate(documentDetailsProvider(result.documentId));
      return result;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
      );
      return null;
    }
  }

  /// Toggles saved status in the repository/backend and returns the new `isSaved` state.
  /// Throws on failure so callers can surface feedback without resetting the summary view.
  Future<bool> toggleSave({SummaryModel? fallbackSummary}) async {
    final current = fallbackSummary ?? state.summary;
    if (current == null) {
      throw Exception('No summary available to save.');
    }
    if (state.isSaving) {
      return current.isSaved;
    }

    state = state.copyWith(isSaving: true, summary: current, error: state.error);
    try {
      final repo = _ref.read(summarizerRepositoryProvider);
      final newSaved = await repo.toggleSaveSummary(current.id);
      state = state.copyWith(
        isSaving: false,
        summary: current.copyWith(isSaved: newSaved),
        error: state.error,
      );
      _ref.invalidate(recentSummariesProvider);
      if (current.documentId.isNotEmpty) {
        _ref.invalidate(documentSummaryProvider(current.documentId));
      }
      if (current.id.isNotEmpty) {
        _ref.invalidate(documentSummaryProvider(current.id));
      }
      return newSaved;
    } catch (e) {
      state = state.copyWith(isSaving: false, summary: current, error: state.error);
      rethrow;
    }
  }
}

final summaryGenerationNotifierProvider =
    StateNotifierProvider<SummaryGenerationNotifier, SummaryGenerationState>((
      ref,
    ) {
      return SummaryGenerationNotifier(ref);
    });

final documentSummaryProvider = FutureProvider.family<SummaryModel?, String>((
  ref,
  documentId,
) async {
  final repo = ref.watch(summarizerRepositoryProvider);
  return repo.getSummaryForDocument(documentId);
});

/// Recent summaries list provider
final recentSummariesProvider = FutureProvider<List<SummaryModel>>((ref) async {
  final repo = ref.watch(summarizerRepositoryProvider);
  return repo.getRecentSummaries();
});
