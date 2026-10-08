import 'question_model.dart';

class QuizSession {
  final String id;
  final String documentId;
  final String documentTitle;
  final List<QuestionModel> questions;
  final Map<int, int?> userAnswers;
  final int currentIndex;
  final bool isSubmitted;
  final int timeSpentSeconds;
  final DateTime startedAt;
  final DateTime? completedAt;

  const QuizSession({
    required this.id,
    required this.documentId,
    required this.documentTitle,
    required this.questions,
    this.userAnswers = const {},
    this.currentIndex = 0,
    this.isSubmitted = false,
    this.timeSpentSeconds = 0,
    required this.startedAt,
    this.completedAt,
  });

  QuizSession copyWith({
    String? id,
    String? documentId,
    String? documentTitle,
    List<QuestionModel>? questions,
    Map<int, int?>? userAnswers,
    int? currentIndex,
    bool? isSubmitted,
    int? timeSpentSeconds,
    DateTime? startedAt,
    DateTime? completedAt,
  }) {
    return QuizSession(
      id: id ?? this.id,
      documentId: documentId ?? this.documentId,
      documentTitle: documentTitle ?? this.documentTitle,
      questions: questions ?? this.questions,
      userAnswers: userAnswers ?? this.userAnswers,
      currentIndex: currentIndex ?? this.currentIndex,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      timeSpentSeconds: timeSpentSeconds ?? this.timeSpentSeconds,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
    );
  }

  int get totalQuestions => questions.length;

  int get answeredQuestionsCount =>
      userAnswers.values.where((ans) => ans != null).length;

  int get correctAnswersCount {
    int count = 0;
    for (int i = 0; i < questions.length; i++) {
      final selected = userAnswers[i];
      if (selected != null && questions[i].isCorrect(selected)) {
        count++;
      }
    }
    return count;
  }

  int get incorrectAnswersCount {
    int count = 0;
    for (int i = 0; i < questions.length; i++) {
      final selected = userAnswers[i];
      if (selected != null && !questions[i].isCorrect(selected)) {
        count++;
      }
    }
    return count;
  }

  int get skippedQuestionsCount => totalQuestions - answeredQuestionsCount;

  double get accuracyPercentage =>
      totalQuestions > 0 ? (correctAnswersCount / totalQuestions) * 100 : 0.0;

  String get formattedTimeSpent {
    final minutes = (timeSpentSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (timeSpentSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  /// Breakdown of performance per concept
  Map<String, ConceptScore> get conceptPerformance {
    final Map<String, ConceptScore> map = {};
    for (int i = 0; i < questions.length; i++) {
      final q = questions[i];
      final current =
          map[q.conceptTitle] ??
          ConceptScore(conceptTitle: q.conceptTitle, total: 0, correct: 0);

      final isAnswerCorrect =
          userAnswers[i] != null && q.isCorrect(userAnswers[i]!);

      map[q.conceptTitle] = ConceptScore(
        conceptTitle: q.conceptTitle,
        total: current.total + 1,
        correct: isAnswerCorrect ? current.correct + 1 : current.correct,
      );
    }
    return map;
  }
}

class ConceptScore {
  final String conceptTitle;
  final int total;
  final int correct;

  const ConceptScore({
    required this.conceptTitle,
    required this.total,
    required this.correct,
  });

  double get percentage => total > 0 ? (correct / total) * 100 : 0.0;
}
