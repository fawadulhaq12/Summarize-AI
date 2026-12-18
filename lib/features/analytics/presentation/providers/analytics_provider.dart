import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../curriculum/presentation/providers/curriculum_provider.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../../smart_recall/presentation/providers/smart_recall_provider.dart';
import '../../domain/models/learning_analytics_model.dart';
import '../../../study_plan/presentation/providers/study_progress_provider.dart';

final learningAnalyticsProvider = Provider<LearningAnalyticsModel>((ref) {
  final docs = ref.watch(documentsNotifierProvider).valueOrNull ?? [];
  final subjects = ref.watch(subjectsNotifierProvider).valueOrNull ?? [];
  final allItems =
      ref.watch(smartRecallItemsNotifierProvider).valueOrNull ?? [];

  // Derived metrics from real recorded learning entities
  final docCount = docs.length;

  int chapterCount = 0;
  for (final s in subjects) {
    if (s.progressPercentage > 50) {
      chapterCount += 1;
    }
  }

  final topicsStudied = allItems.length;

  final dueCount = allItems.where((i) => i.isDueToday && !i.isCompleted).length;
  final now = DateTime.now();
  final progress = ref
      .watch(studyProgressProvider(DateTime(now.year, now.month, now.day)))
      .valueOrNull;
  final daily = progress?['daily'] as Map? ?? {};
  final weakCount = (progress?['weak_topics'] as List?)?.length ?? 0;
  final masteredCount = allItems.where((i) => i.repetitions >= 3).length;

  return LearningAnalyticsModel(
    documentsUploaded: docCount,
    chaptersCompleted: chapterCount,
    topicsStudied: topicsStudied,
    mcqsAttempted:
        (daily['correct'] as int? ?? 0) + (daily['incorrect'] as int? ?? 0),
    quizAccuracy: (daily['quiz_accuracy'] as num?)?.toDouble() ?? 0,
    flashcardsReviewed: daily['flashcards'] as int? ?? 0,
    totalStudyMinutes: 0,
    conceptsMastered: masteredCount,
    weakConceptsCount: weakCount,
    dueRevisionsCount: dueCount,
    currentStreakDays: 0,
  );
});
