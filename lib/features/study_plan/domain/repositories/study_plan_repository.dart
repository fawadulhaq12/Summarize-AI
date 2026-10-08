import '../models/review_event_model.dart';
import '../models/study_plan_model.dart';

abstract class StudyPlanRepository {
  Future<StudyPlanModel?> getStudyPlanForDocument(String documentId);
  Future<void> saveStudyPlan(StudyPlanModel plan);
  Future<List<ReviewEventModel>> getReviewEvents({
    DateTime? start,
    DateTime? end,
  });
  Future<void> updateEventStatus(String eventId, ReviewSessionStatus status);
}
