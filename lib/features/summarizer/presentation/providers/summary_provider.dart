import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/mock_summarizer_repository.dart';
import '../../domain/models/summary_model.dart';
import '../../domain/models/summary_source.dart';
import '../../domain/repositories/summarizer_repository.dart';

final summarizerRepositoryProvider = Provider<CurriculumOrSummarizerRepo>((
  ref,
) {
  return MockSummarizerRepository();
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

  void register(SummarySource source) {
    state = {...state, source.id: source};
  }

  SummarySource? getSource(String id) => state[id];
}

final selectedSummaryTypeProvider = StateProvider<SummaryType>(
  (ref) => SummaryType.simpleExplanation,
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

final extractKeyConceptsProvider = StateProvider<bool>((ref) => true);
final extractFormulasProvider = StateProvider<bool>((ref) => true);
final extractExamPointsProvider = StateProvider<bool>((ref) => true);
final autoGenerateFlashcardsNotificationProvider = StateProvider<bool>(
  (ref) => true,
);

class SummaryGenerationState {
  final bool isLoading;
  final SummaryModel? summary;
  final String? error;

  const SummaryGenerationState({
    this.isLoading = false,
    this.summary,
    this.error,
  });

  SummaryGenerationState copyWith({
    bool? isLoading,
    SummaryModel? summary,
    String? error,
  }) {
    return SummaryGenerationState(
      isLoading: isLoading ?? this.isLoading,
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
  }) async {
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
      );

      state = state.copyWith(isLoading: false, summary: result);
      _ref.invalidate(recentSummariesProvider);
      return result;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to generate summary: $e',
      );
      return null;
    }
  }

  Future<void> toggleSave() async {
    final current = state.summary;
    if (current == null) return;

    final repo = _ref.read(summarizerRepositoryProvider);
    await repo.toggleSaveSummary(current.id);
    state = state.copyWith(
      summary: current.copyWith(isSaved: !current.isSaved),
    );
    _ref.invalidate(recentSummariesProvider);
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
