import '../models/flashcard_model.dart';

abstract class FlashcardsRepository {
  Future<List<FlashcardModel>> getFlashcardsForDocument(String documentId);
  Future<void> saveFlashcard(FlashcardModel card);
  Future<void> toggleBookmark(String cardId);
}
