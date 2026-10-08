import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/mock_flashcards_repository.dart';
import '../../domain/models/flashcard_model.dart';
import '../../domain/repositories/flashcards_repository.dart';
import '../../domain/scheduler/flashcard_scheduler.dart';
import '../../../smart_recall/domain/models/recall_item_model.dart';
import '../../../smart_recall/presentation/providers/smart_recall_provider.dart';

final flashcardsRepositoryProvider = Provider<FlashcardsRepository>((ref) {
  return MockFlashcardsRepository();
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

  const FlashcardsSessionState({
    this.cards = const [],
    this.currentIndex = 0,
    this.isFlipped = false,
    this.reviewedCardIds = const {},
    this.isLoading = false,
    this.error,
  });

  FlashcardsSessionState copyWith({
    List<FlashcardModel>? cards,
    int? currentIndex,
    bool? isFlipped,
    Set<String>? reviewedCardIds,
    bool? isLoading,
    String? error,
  }) {
    return FlashcardsSessionState(
      cards: cards ?? this.cards,
      currentIndex: currentIndex ?? this.currentIndex,
      isFlipped: isFlipped ?? this.isFlipped,
      reviewedCardIds: reviewedCardIds ?? this.reviewedCardIds,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }

  int get totalCards => cards.length;
  int get reviewedCount => reviewedCardIds.length;
  bool get isSessionCompleted => totalCards > 0 && reviewedCount >= totalCards;
}

class FlashcardsSessionNotifier extends StateNotifier<FlashcardsSessionState> {
  final Ref _ref;
  final String _documentId;

  FlashcardsSessionNotifier(this._ref, this._documentId)
    : super(const FlashcardsSessionState(isLoading: true)) {
    loadCards();
  }

  Future<void> loadCards() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final repo = _ref.read(flashcardsRepositoryProvider);
      final cards = await repo.getFlashcardsForDocument(_documentId);
      state = state.copyWith(
        cards: cards,
        isLoading: false,
        currentIndex: 0,
        isFlipped: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load flashcards: $e',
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
    if (state.cards.isEmpty) return;

    final currentCard = state.cards[state.currentIndex];
    final scheduler = _ref.read(flashcardSchedulerProvider);
    final repo = _ref.read(flashcardsRepositoryProvider);

    final scheduledCard = scheduler.scheduleNextReview(currentCard, feedback);
    await repo.saveFlashcard(scheduledCard);

    // Sync rating to Smart Recall SM-2 engine
    try {
      final recallRating = switch (feedback) {
        FlashcardReviewFeedback.again => RecallRating.again,
        FlashcardReviewFeedback.hard => RecallRating.hard,
        FlashcardReviewFeedback.good => RecallRating.good,
        FlashcardReviewFeedback.easy => RecallRating.easy,
      };
      _ref
          .read(smartRecallItemsNotifierProvider.notifier)
          .submitReview(itemId: currentCard.id, rating: recallRating);
    } catch (_) {}

    final updatedCards = List<FlashcardModel>.from(state.cards);
    updatedCards[state.currentIndex] = scheduledCard;

    final updatedReviewed = Set<String>.from(state.reviewedCardIds)
      ..add(currentCard.id);

    // If there is a next card, advance automatically
    int nextIdx = state.currentIndex;
    if (state.currentIndex < state.cards.length - 1) {
      nextIdx = state.currentIndex + 1;
    }

    state = state.copyWith(
      cards: updatedCards,
      reviewedCardIds: updatedReviewed,
      currentIndex: nextIdx,
      isFlipped: false,
    );
  }

  Future<void> toggleBookmark(String cardId) async {
    final repo = _ref.read(flashcardsRepositoryProvider);
    await repo.toggleBookmark(cardId);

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
      return FlashcardsSessionNotifier(ref, docId);
    });
