import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/mock_quiz_repository.dart';
import '../../domain/models/quiz_session_model.dart';
import '../../domain/repositories/quiz_repository.dart';

final quizRepositoryProvider = Provider<QuizRepository>((ref) {
  return MockQuizRepository();
});

// Generator State & Notifier
class QuizGeneratorState {
  final int questionCount;
  final String difficulty;
  final Set<String> selectedConcepts;
  final bool isGenerating;
  final String? errorMessage;
  final QuizSession? createdSession;

  const QuizGeneratorState({
    this.questionCount = 10,
    this.difficulty = 'Mixed',
    this.selectedConcepts = const {},
    this.isGenerating = false,
    this.errorMessage,
    this.createdSession,
  });

  QuizGeneratorState copyWith({
    int? questionCount,
    String? difficulty,
    Set<String>? selectedConcepts,
    bool? isGenerating,
    String? errorMessage,
    QuizSession? createdSession,
  }) {
    return QuizGeneratorState(
      questionCount: questionCount ?? this.questionCount,
      difficulty: difficulty ?? this.difficulty,
      selectedConcepts: selectedConcepts ?? this.selectedConcepts,
      isGenerating: isGenerating ?? this.isGenerating,
      errorMessage: errorMessage,
      createdSession: createdSession ?? this.createdSession,
    );
  }
}

class QuizGeneratorNotifier extends StateNotifier<QuizGeneratorState> {
  final Ref _ref;

  QuizGeneratorNotifier(this._ref) : super(const QuizGeneratorState());

  void setQuestionCount(int count) {
    state = state.copyWith(questionCount: count);
  }

  void setDifficulty(String difficulty) {
    state = state.copyWith(difficulty: difficulty);
  }

  void toggleConcept(String conceptTitle) {
    final updated = Set<String>.from(state.selectedConcepts);
    if (updated.contains(conceptTitle)) {
      updated.remove(conceptTitle);
    } else {
      updated.add(conceptTitle);
    }
    state = state.copyWith(selectedConcepts: updated);
  }

  void selectAllConcepts() {
    state = state.copyWith(selectedConcepts: {});
  }

  Future<QuizSession?> generateSession({
    required String documentId,
    required String documentTitle,
  }) async {
    state = state.copyWith(isGenerating: true, errorMessage: null);

    try {
      final repo = _ref.read(quizRepositoryProvider);
      final session = await repo.generateQuizSession(
        documentId: documentId,
        documentTitle: documentTitle,
        questionCount: state.questionCount,
        difficulty: state.difficulty,
        selectedConcepts: state.selectedConcepts.isNotEmpty
            ? state.selectedConcepts.toList()
            : null,
      );

      state = state.copyWith(isGenerating: false, createdSession: session);
      return session;
    } catch (e) {
      state = state.copyWith(
        isGenerating: false,
        errorMessage: 'Failed to generate practice session: $e',
      );
      return null;
    }
  }
}

final quizGeneratorNotifierProvider =
    StateNotifierProvider<QuizGeneratorNotifier, QuizGeneratorState>((ref) {
      return QuizGeneratorNotifier(ref);
    });

// Quiz Practice Notifier
class QuizPracticeNotifier extends StateNotifier<AsyncValue<QuizSession>> {
  final Ref _ref;
  final String _sessionId;
  Timer? _timer;
  bool _isTimerActive = true;

  QuizPracticeNotifier(this._ref, this._sessionId)
    : super(const AsyncValue.loading()) {
    _loadSession();
  }

  bool get isTimerActive => _isTimerActive;

  Future<void> _loadSession() async {
    try {
      final repo = _ref.read(quizRepositoryProvider);
      final session = await repo.getQuizSession(_sessionId);
      if (session != null) {
        state = AsyncValue.data(session);
        if (!session.isSubmitted) {
          _startTimer();
        }
      } else {
        state = AsyncValue.error('Quiz session not found', StackTrace.current);
      }
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final current = state.valueOrNull;
      if (current != null && !current.isSubmitted && _isTimerActive) {
        final updated = current.copyWith(
          timeSpentSeconds: current.timeSpentSeconds + 1,
        );
        state = AsyncValue.data(updated);
        // Periodically persist elapsed time
        if (updated.timeSpentSeconds % 5 == 0) {
          _ref.read(quizRepositoryProvider).saveQuizSession(updated);
        }
      }
    });
  }

  void toggleTimer() {
    _isTimerActive = !_isTimerActive;
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncValue.data(current);
    }
  }

  void selectAnswer(int optionIndex) {
    final session = state.valueOrNull;
    if (session == null || session.isSubmitted) return;

    final updatedAnswers = Map<int, int?>.from(session.userAnswers);
    updatedAnswers[session.currentIndex] = optionIndex;

    final updated = session.copyWith(userAnswers: updatedAnswers);
    state = AsyncValue.data(updated);
    _ref.read(quizRepositoryProvider).saveQuizSession(updated);
  }

  void nextQuestion() {
    final session = state.valueOrNull;
    if (session == null) return;
    if (session.currentIndex < session.totalQuestions - 1) {
      final updated = session.copyWith(currentIndex: session.currentIndex + 1);
      state = AsyncValue.data(updated);
      _ref.read(quizRepositoryProvider).saveQuizSession(updated);
    }
  }

  void previousQuestion() {
    final session = state.valueOrNull;
    if (session == null) return;
    if (session.currentIndex > 0) {
      final updated = session.copyWith(currentIndex: session.currentIndex - 1);
      state = AsyncValue.data(updated);
      _ref.read(quizRepositoryProvider).saveQuizSession(updated);
    }
  }

  void goToQuestion(int index) {
    final session = state.valueOrNull;
    if (session == null) return;
    if (index >= 0 && index < session.totalQuestions) {
      final updated = session.copyWith(currentIndex: index);
      state = AsyncValue.data(updated);
      _ref.read(quizRepositoryProvider).saveQuizSession(updated);
    }
  }

  void skipQuestion() {
    final session = state.valueOrNull;
    if (session == null || session.isSubmitted) return;
    nextQuestion();
  }

  Future<void> submitQuiz() async {
    final session = state.valueOrNull;
    if (session == null || session.isSubmitted) {
      return; // Prevent double submission
    }

    _timer?.cancel();
    final completed = session.copyWith(
      isSubmitted: true,
      completedAt: DateTime.now(),
    );

    state = AsyncValue.data(completed);
    await _ref.read(quizRepositoryProvider).saveQuizSession(completed);
  }

  Future<void> retry() async {
    try {
      final repo = _ref.read(quizRepositoryProvider);
      final reset = await repo.retryQuizSession(_sessionId);
      state = AsyncValue.data(reset);
      _startTimer();
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

final quizPracticeNotifierProvider =
    StateNotifierProvider.family<
      QuizPracticeNotifier,
      AsyncValue<QuizSession>,
      String
    >((ref, sessionId) {
      return QuizPracticeNotifier(ref, sessionId);
    });
