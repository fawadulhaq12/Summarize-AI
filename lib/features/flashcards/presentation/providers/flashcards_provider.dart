import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../study/data/api_learning_practice_repository.dart';
import '../../domain/models/flashcard_model.dart';
import '../../domain/repositories/flashcards_repository.dart';
import '../../domain/scheduler/flashcard_scheduler.dart';
import '../../../smart_recall/presentation/providers/smart_recall_provider.dart';

final flashcardsRepositoryProvider = Provider<FlashcardsRepository>((ref) {
  ref.watch(authNotifierProvider.select((auth) => auth.valueOrNull?.id));
  return ApiLearningPracticeRepository(ref.watch(dioClientProvider));
});

final flashcardSchedulerProvider = Provider<FlashcardScheduler>((ref) {
  return const RuleBasedFlashcardScheduler();
});

class FlashcardsSessionState {
  final List<FlashcardModel> cards;
  final int currentIndex;
  final bool isFlipped;
  final Set<String> reviewedCardIds;
  final bool isLoading;
  final String? error;
  final String? operationError;

  const FlashcardsSessionState({
    this.cards = const [],
    this.currentIndex = 0,
    this.isFlipped = false,
    this.reviewedCardIds = const {},
    this.isLoading = false,
    this.error,
    this.operationError,
  });

  FlashcardsSessionState copyWith({
    List<FlashcardModel>? cards,
    int? currentIndex,
    bool? isFlipped,
    Set<String>? reviewedCardIds,
    bool? isLoading,
    String? error,
    String? operationError,
  }) {
    return FlashcardsSessionState(
      cards: cards ?? this.cards,
      currentIndex: currentIndex ?? this.currentIndex,
      isFlipped: isFlipped ?? this.isFlipped,
      reviewedCardIds: reviewedCardIds ?? this.reviewedCardIds,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      operationError: operationError,
    );
  }

  int get totalCards => cards.length;
  int get reviewedCount => reviewedCardIds.length;
  bool get isSessionCompleted => totalCards > 0 && reviewedCount >= totalCards;
}

class FlashcardsSessionNotifier extends StateNotifier<FlashcardsSessionState> {
  final Ref _ref;
  final String _documentId;
  bool _saving = false;

  FlashcardsSessionNotifier(this._ref, this._documentId)
    : super(const FlashcardsSessionState(isLoading: true)) {
    loadCards();
  }

  Future<void> loadCards() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final repo = _ref.read(flashcardsRepositoryProvider);
      final cards = await repo.getFlashcardsForDocument(_documentId);
      if (!mounted) return;
      _ref.invalidate(documentsNotifierProvider);
      _ref.invalidate(documentDetailsProvider(_documentId));
      state = state.copyWith(
        cards: cards,
        isLoading: false,
        currentIndex: 0,
        isFlipped: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        error: learningPracticeError(e),
      );
    }
  }

  void flipCard() {
    state = state.copyWith(isFlipped: !state.isFlipped);
  }

  void nextCard() {
    if (state.currentIndex < state.cards.length - 1) {
      state = state.copyWith(
        currentIndex: state.currentIndex + 1,
        isFlipped: false,
      );
    }
  }

  void previousCard() {
    if (state.currentIndex > 0) {
      state = state.copyWith(
        currentIndex: state.currentIndex - 1,
        isFlipped: false,
      );
    }
  }

  void goToCard(int index) {
    if (index >= 0 && index < state.cards.length) {
      state = state.copyWith(currentIndex: index, isFlipped: false);
    }
  }

  Future<void> rateCard(FlashcardReviewFeedback feedback) async {
    if (state.cards.isEmpty || _saving || state.isSessionCompleted) return;
    _saving = true;

    final currentCard = state.cards[state.currentIndex];
    final scheduler = _ref.read(flashcardSchedulerProvider);
    final repo = _ref.read(flashcardsRepositoryProvider);

    final scheduledCard = scheduler.scheduleNextReview(currentCard, feedback);
    try {
      await repo.saveFlashcard(scheduledCard);
    } catch (_) {
      if (mounted) state = state.copyWith(operationError: 'Could not save your review. Please try again.');
      return;
    } finally {
      _saving = false;
    }
    if (!mounted) return;

    // Recall now reads the same durable card instead of rating it twice.
    _ref.invalidate(smartRecallAllItemsProvider);
    _ref.invalidate(smartRecallWeakConceptsProvider);
    _ref.invalidate(smartRecallDueItemsProvider);
    _ref.invalidate(smartRecallItemsNotifierProvider);

    if (!mounted) return;
    final updatedCards = List<FlashcardModel>.from(state.cards);
    final cardIndex = updatedCards.indexWhere((card) => card.id == currentCard.id);
    if (cardIndex < 0) return;
    updatedCards[cardIndex] = scheduledCard;

    final updatedReviewed = Set<String>.from(state.reviewedCardIds)
      ..add(currentCard.id);

    // If there is a next card, advance automatically
    int nextIdx = cardIndex;
    if (cardIndex < state.cards.length - 1) {
      nextIdx = cardIndex + 1;
    }

    state = state.copyWith(
      cards: updatedCards,
      reviewedCardIds: updatedReviewed,
      currentIndex: nextIdx,
      isFlipped: false,
    );
  }

  Future<void> toggleBookmark(String cardId) async {
    if (_saving) return;
    _saving = true;
    final repo = _ref.read(flashcardsRepositoryProvider);
    try {
      await repo.toggleBookmark(cardId);
    } catch (_) {
      if (mounted) state = state.copyWith(operationError: 'Could not save your bookmark. Please try again.');
      return;
    } finally {
      _saving = false;
    }
    if (!mounted) return;

    final updatedCards = state.cards.map((c) {
      if (c.id == cardId) {
        return c.copyWith(isBookmarked: !c.isBookmarked);
      }
      return c;
    }).toList();

    state = state.copyWith(cards: updatedCards);
  }

  void resetSession() {
    state = state.copyWith(
      currentIndex: 0,
      isFlipped: false,
      reviewedCardIds: {},
    );
  }
}

final flashcardsSessionProvider =
    StateNotifierProvider.family<
      FlashcardsSessionNotifier,
      FlashcardsSessionState,
      String
    >((ref, docId) {
      ref.watch(flashcardsRepositoryProvider);
      return FlashcardsSessionNotifier(ref, docId);
    });
