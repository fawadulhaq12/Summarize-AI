import '../models/quiz_session_model.dart';

abstract class QuizRepository {
  Future<QuizSession> generateQuizSession({
    required String documentId,
    required String documentTitle,
    required int questionCount,
    required String difficulty,
    List<String>? selectedConcepts,
  });

  Future<QuizSession?> getQuizSession(String sessionId);

  Future<void> saveQuizSession(QuizSession session);

  Future<QuizSession> retryQuizSession(String sessionId);
}
