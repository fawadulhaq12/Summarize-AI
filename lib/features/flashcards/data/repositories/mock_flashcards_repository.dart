import '../../domain/models/flashcard_model.dart';
import '../../domain/repositories/flashcards_repository.dart';

class MockFlashcardsRepository implements FlashcardsRepository {
  final Map<String, List<FlashcardModel>> _cache = {};

  MockFlashcardsRepository() {
    _initDefaultCards();
  }

  void _initDefaultCards() {
    _cache['doc-1'] = [
      FlashcardModel(
        id: 'fc-1',
        documentId: 'doc-1',
        front: 'What is Supervised Learning?',
        back:
            'A foundational paradigm where algorithms learn an inference function from labelled training pairs consisting of input objects and desired ground-truth target outputs.',
        conceptTitle: 'Supervised Learning',
        pageReference: 'Page 3',
        isBookmarked: false,
      ),
      FlashcardModel(
        id: 'fc-2',
        documentId: 'doc-1',
        front: 'Define Gradient Descent Optimization',
        back:
            'An iterative first-order optimization algorithm that calculates partial derivatives of the loss function and updates model parameters in the direction of steepest descent.',
        conceptTitle: 'Gradient Descent Optimization',
        pageReference: 'Page 5',
        isBookmarked: true,
      ),
      FlashcardModel(
        id: 'fc-3',
        documentId: 'doc-1',
        front: 'How does L2 Regularization mitigate Overfitting?',
        back:
            'By adding a penalty proportional to the sum of squared weight values (weight decay) to the objective loss function, discouraging large parameter coefficients.',
        conceptTitle: 'Overfitting & Regularization',
        pageReference: 'Page 7',
        isBookmarked: false,
      ),
      FlashcardModel(
        id: 'fc-4',
        documentId: 'doc-1',
        front: 'Why are Non-Linear Activation Functions indispensable?',
        back:
            'Without non-linear activations (e.g. ReLU, GELU), any sequence of linear dense layers collapses mathematically into a single linear matrix transformation, eliminating expressive capacity.',
        conceptTitle: 'Activation Functions',
        pageReference: 'Page 11',
        isBookmarked: false,
      ),
      FlashcardModel(
        id: 'fc-5',
        documentId: 'doc-1',
        front: 'What role does the Chain Rule play in Backpropagation?',
        back:
            'It allows computing the composite derivative of the objective scalar loss with respect to individual weights in reverse topological order from output to input layers.',
        conceptTitle: 'Neural Networks Architecture',
        pageReference: 'Page 10',
        isBookmarked: false,
      ),
    ];
  }

  @override
  Future<List<FlashcardModel>> getFlashcardsForDocument(
    String documentId,
  ) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final cards = _cache[documentId];
    if (cards != null) {
      return List.from(cards);
    }

    // Default fallback cards for any other document
    return [
      FlashcardModel(
        id: 'fc-gen-1',
        documentId: documentId,
        front: 'Core Thesis & Primary Objective',
        back:
            'Summarizes the essential hypothesis, methodological framework, and empirical findings presented across key sections of this document.',
        conceptTitle: 'Foundational Knowledge',
        pageReference: 'Page 1',
      ),
      FlashcardModel(
        id: 'fc-gen-2',
        documentId: documentId,
        front: 'Key Theoretical Paradigm',
        back:
            'Presents the structured conceptual model utilized to formulate solutions and validate baseline performance metrics.',
        conceptTitle: 'Theoretical Framework',
        pageReference: 'Page 2',
      ),
    ];
  }

  @override
  Future<void> saveFlashcard(FlashcardModel card) async {
    final list = _cache[card.documentId] ?? [];
    final idx = list.indexWhere((c) => c.id == card.id);
    if (idx != -1) {
      list[idx] = card;
    } else {
      list.add(card);
    }
    _cache[card.documentId] = list;
  }

  @override
  Future<void> toggleBookmark(String cardId) async {
    for (final docId in _cache.keys) {
      final list = _cache[docId]!;
      final idx = list.indexWhere((c) => c.id == cardId);
      if (idx != -1) {
        list[idx] = list[idx].copyWith(isBookmarked: !list[idx].isBookmarked);
        break;
      }
    }
  }
}
