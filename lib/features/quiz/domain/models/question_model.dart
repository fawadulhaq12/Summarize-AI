enum QuestionDifficulty {
  easy('Easy'),
  medium('Medium'),
  hard('Hard');

  final String label;
  const QuestionDifficulty(this.label);
}

class QuestionModel {
  final String id;
  final String documentId;
  final String text;
  final List<String> options;
  final int correctAnswerIndex;
  final String explanation;
  final String conceptTitle;
  final String? sourcePageReference;
  final QuestionDifficulty difficulty;

  const QuestionModel({
    required this.id,
    required this.documentId,
    required this.text,
    required this.options,
    required this.correctAnswerIndex,
    required this.explanation,
    required this.conceptTitle,
    this.sourcePageReference,
    this.difficulty = QuestionDifficulty.medium,
  });

  bool isCorrect(int selectedIndex) => selectedIndex == correctAnswerIndex;
}
