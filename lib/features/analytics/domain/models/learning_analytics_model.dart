class LearningAnalyticsModel {
  // Content Viewed Metrics
  final int documentsUploaded;
  final int chaptersCompleted;
  final int topicsStudied;

  // Practice Completed Metrics
  final int mcqsAttempted;
  final double quizAccuracy;
  final int flashcardsReviewed;
  final int totalStudyMinutes;

  // Concept Mastery Metrics
  final int conceptsMastered;
  final int weakConceptsCount;
  final int dueRevisionsCount;
  final int currentStreakDays;

  const LearningAnalyticsModel({
    required this.documentsUploaded,
    required this.chaptersCompleted,
    required this.topicsStudied,
    required this.mcqsAttempted,
    required this.quizAccuracy,
    required this.flashcardsReviewed,
    required this.totalStudyMinutes,
    required this.conceptsMastered,
    required this.weakConceptsCount,
    required this.dueRevisionsCount,
    required this.currentStreakDays,
  });
}
