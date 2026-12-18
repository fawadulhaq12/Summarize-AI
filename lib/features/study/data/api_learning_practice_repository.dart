import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/request_failure_message.dart';
import '../../../core/utils/record_id.dart';
import '../../concepts/domain/models/concept_model.dart';
import '../../concepts/domain/repositories/concepts_repository.dart';
import '../../flashcards/domain/models/flashcard_model.dart';
import '../../flashcards/domain/repositories/flashcards_repository.dart';
import '../../quiz/domain/models/question_model.dart';
import '../../quiz/domain/models/quiz_session_model.dart';
import '../../quiz/domain/repositories/quiz_repository.dart';

String learningPracticeError(Object error) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    final payload = error.response?.data;
    if (status == 401) return 'Your session expired. Sign in again.';
    if ((status == 422 || status == 429 || status == 503) &&
        payload is Map &&
        payload['detail'] is String) {
      return payload['detail'] as String;
    }
    return requestFailureMessage(error, 'Learning practice');
  }
  return 'Could not prepare learning material. Please try again.';
}

class ApiLearningPracticeRepository
    implements QuizRepository, FlashcardsRepository, ConceptsRepository {
  ApiLearningPracticeRepository(this.client);

  final DioClient client;
  final Map<String, String> _cardDeck = {};
  final Map<String, String> _pendingQuizRequests = {};
  static const _generation = Duration(seconds: 140);

  Map<String, dynamic> _map(dynamic value) =>
      Map<String, dynamic>.from(value as Map);
  DateTime? _date(dynamic value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  @override
  Future<List<ConceptModel>> getConceptsForDocument(String documentId) async {
    final response = await client.dio.get(
      '/practice/documents/$documentId/concepts',
    );
    return (response.data as List).map((value) {
      final row = _map(value);
      return ConceptModel(
        id: row['id'] as String,
        documentId: documentId,
        title: row['title'] as String,
        explanation: row['explanation'] as String,
        importance: ConceptImportance.values.byName(
          row['importance'] as String,
        ),
        sourcePage: row['source_page'] as int?,
        category: row['category'] as String?,
      );
    }).toList();
  }

  QuizSession _quiz(dynamic value) {
    final row = _map(value);
    final progress = _map(row['progress'] ?? {});
    final doc = row['document_id'] as String;
    final questions = (row['items'] as List).map((value) {
      final item = _map(value);
      return QuestionModel(
        id: item['id'] as String,
        documentId: doc,
        text: item['question'] as String,
        options: List<String>.from(item['options'] as List),
        correctAnswerIndex: (item['correct'] as List).single as int,
        explanation: item['explanation'] as String,
        conceptTitle: item['topic'] as String,
        sourcePageReference: item['reference'] as String?,
        difficulty: QuestionDifficulty.values.firstWhere(
          (d) => d.label == item['difficulty'],
        ),
      );
    }).toList();
    return QuizSession(
      id: row['id'] as String,
      documentId: doc,
      documentTitle: row['title'] as String,
      questions: questions,
      userAnswers: _map(
        progress['answers'] ?? {},
      ).map((key, value) => MapEntry(int.parse(key), value as int?)),
      currentIndex: (progress['index'] as int?) ?? 0,
      isSubmitted: progress['submitted'] == true,
      timeSpentSeconds: (progress['elapsed'] as int?) ?? 0,
      startedAt: _date(progress['started_at'] ?? row['created_at'])!,
      completedAt: _date(progress['completed_at']),
    );
  }

  @override
  Future<QuizSession> generateQuizSession({
    required String documentId,
    required String documentTitle,
    required int questionCount,
    required String difficulty,
    List<String>? selectedConcepts,
  }) async {
    final choices = [...?selectedConcepts]..sort();
    final fingerprint = '$documentId/$questionCount/$difficulty/${choices.join(',')}';
    final requestId = _pendingQuizRequests.putIfAbsent(fingerprint, newRecordId);
    final response = await client.dio.post(
      '/practice/documents/$documentId/quiz',
      data: {
        'count': questionCount,
        'difficulty': difficulty,
        'concepts': choices,
        'request_id': requestId,
      },
      options: Options(receiveTimeout: _generation),
    );
    final session = _quiz(response.data);
    _pendingQuizRequests.remove(fingerprint);
    return session;
  }

  @override
  Future<QuizSession?> getQuizSession(String sessionId) async {
    try {
      return _quiz((await client.dio.get('/practice/quiz/$sessionId')).data);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<void> saveQuizSession(QuizSession session) async {
    await client.dio.put(
      '/practice/quiz/${session.id}',
      data: {
        'answers': session.userAnswers.map(
          (key, value) => MapEntry('$key', value),
        ),
        'index': session.currentIndex,
        'elapsed': session.timeSpentSeconds,
        'submitted': session.isSubmitted,
      },
    );
  }

  @override
  Future<QuizSession> retryQuizSession(String sessionId) async =>
      _quiz((await client.dio.post('/practice/quiz/$sessionId/retry')).data);

  @override
  Future<List<FlashcardModel>> getFlashcardsForDocument(
    String documentId,
  ) async {
    final response = await client.dio.post(
      '/practice/documents/$documentId/flashcards',
      options: Options(receiveTimeout: _generation),
    );
    return decodeDeck(response.data);
  }

  List<FlashcardModel> decodeDeck(dynamic value) {
    final row = _map(value);
    final documentId = row['document_id'] as String;
    final progress = _map(row['progress']);
    return (row['items'] as List).map((value) {
      final item = _map(value);
      final id = item['id'] as String;
      _cardDeck[id] = row['id'] as String;
      final state = _map(progress[id] ?? {});
      return FlashcardModel(
        id: id,
        documentId: documentId,
        front: item['front'] as String,
        back: item['back'] as String,
        conceptTitle: item['topic'] as String,
        pageReference: item['reference'] as String?,
        isBookmarked: state['bookmarked'] == true,
        intervalDays: (state['interval_days'] as int?) ?? 1,
        repetitionCount: (state['repetition_count'] as int?) ?? 0,
        easeFactor: (state['ease_factor'] as num?)?.toDouble() ?? 2.5,
        nextReviewDate: _date(state['next_review_date']),
      );
    }).toList();
  }

  String _deck(String id) =>
      _cardDeck[id] ?? (throw StateError('Open the flashcard deck again.'));

  @override
  Future<void> saveFlashcard(FlashcardModel card) async {
    await client.dio.put(
      '/practice/flashcards/${_deck(card.id)}/${card.id}',
      data: {
        'interval_days': card.intervalDays,
        'repetition_count': card.repetitionCount,
        'ease_factor': card.easeFactor,
        'next_review_date': card.nextReviewDate.toUtc().toIso8601String(),
      },
    );
  }

  @override
  Future<void> toggleBookmark(String cardId) async {
    await client.dio.post(
      '/practice/flashcards/${_deck(cardId)}/$cardId/bookmark',
    );
  }
}
