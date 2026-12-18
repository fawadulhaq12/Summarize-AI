import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_schedule_rules.dart';
import '../../domain/repositories/study_plan_repository.dart';

class MockStudyPlanRepository implements StudyPlanRepository {
  final Map<String, StudyPlanModel> _plans = {};
  final List<ReviewEventModel> _events = [];

  MockStudyPlanRepository() {
    _initDefaultData();
  }

  void _initDefaultData() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _plans['doc-1'] = StudyPlanModel(
      id: 'plan-doc-1',
      documentId: 'doc-1',
      documentTitle: 'Machine Learning Foundations.pdf',
      contentType: LearningMode.quiz,
      intervalMinutes: 60,
      maxNotifications: 5,
      activeStartHour: 9,
      activeStartMinute: 0,
      activeEndHour: 18,
      activeEndMinute: 0,
      date: today.subtract(const Duration(days: 3)),
      notificationsEnabled: true,
    );

    // Seed events across yesterday, today, and future days
    _events.addAll([
      // Yesterday
      ReviewEventModel(
        id: 'rev-yesterday-1',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.flashcards,
        scheduledDateTime: today.subtract(
          const Duration(days: 1, hours: -10),
        ), // 10:00 AM yesterday
        status: ReviewSessionStatus.completed,
      ),
      ReviewEventModel(
        id: 'rev-yesterday-2',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.quiz,
        scheduledDateTime: today.subtract(
          const Duration(days: 1, hours: -15),
        ), // 3:00 PM yesterday
        status: ReviewSessionStatus.missed,
      ),

      // Today
      ReviewEventModel(
        id: 'rev-today-1',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.quiz,
        scheduledDateTime: today.add(
          const Duration(hours: 10),
        ), // 10:00 AM today
        status: ReviewSessionStatus.completed,
      ),
      ReviewEventModel(
        id: 'rev-today-2',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.flashcards,
        scheduledDateTime: today.add(
          const Duration(hours: 14),
        ), // 2:00 PM today
        status: ReviewSessionStatus.pending,
      ),
      ReviewEventModel(
        id: 'rev-today-3',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.keyPoints,
        scheduledDateTime: today.add(
          const Duration(hours: 17),
        ), // 5:00 PM today
        status: ReviewSessionStatus.scheduled,
      ),

      // Tomorrow
      ReviewEventModel(
        id: 'rev-tomorrow-1',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.quiz,
        scheduledDateTime: today.add(const Duration(days: 1, hours: 10)),
        status: ReviewSessionStatus.scheduled,
      ),
      ReviewEventModel(
        id: 'rev-tomorrow-2',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.flashcards,
        scheduledDateTime: today.add(
          const Duration(days: 1, hours: 14, minutes: 30),
        ),
        status: ReviewSessionStatus.scheduled,
      ),

      // Day after tomorrow
      ReviewEventModel(
        id: 'rev-future-1',
        planId: 'plan-doc-1',
        documentId: 'doc-1',
        documentTitle: 'Machine Learning Foundations.pdf',
        mode: LearningMode.quiz,
        scheduledDateTime: today.add(const Duration(days: 2, hours: 11)),
        status: ReviewSessionStatus.scheduled,
      ),
    ]);
  }

  @override
  Future<StudyPlanModel?> getStudyPlanForDocument(String documentId) async {
    return _plans[documentId];
  }

  @override
  Future<void> saveStudyPlan(StudyPlanModel plan) async {
    if (plan.documentId != null) {
      _plans[plan.documentId!] = plan;
    }

    final now = DateTime.now();
    final rules = StudyScheduleRules(now, Duration.zero);
    final topics = plan.selectedTopics.isNotEmpty
        ? plan.selectedTopics.toList()
        : (plan.availableTopics.isNotEmpty
            ? plan.availableTopics
            : ['Core Concepts']);
    final mode = plan.contentType ?? LearningMode.quiz;

    // Remove any previously scheduled future events for this document to avoid duplicates
    _events.removeWhere((e) =>
        e.documentId == plan.documentId &&
        e.scheduledDateTime.isAfter(now));
    final slots = rules.futureSlots(plan);
    for (final (index, instant) in slots.indexed) {
      final topic = topics[index % topics.length];
      _events.add(
        ReviewEventModel(
          id: 'rev-${plan.id}-${instant.millisecondsSinceEpoch}',
          planId: plan.id,
          documentId: plan.documentId ?? '',
          documentTitle: '${plan.documentTitle ?? "Document"} • $topic',
          mode: mode,
          scheduledDateTime: instant,
          status: ReviewSessionStatus.scheduled,
        ),
      );
    }
  }

  @override
  Future<List<ReviewEventModel>> getReviewEvents({
    DateTime? start,
    DateTime? end,
  }) async {
    await Future.delayed(const Duration(milliseconds: 100));
    var list = List<ReviewEventModel>.from(_events);

    if (start != null) {
      list = list.where((e) => !e.scheduledDateTime.isBefore(start)).toList();
    }
    if (end != null) {
      list = list.where((e) => !e.scheduledDateTime.isAfter(end)).toList();
    }

    list.sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    return list;
  }

  @override
  Future<void> updateEventStatus(
    String eventId,
    ReviewSessionStatus status,
  ) async {
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx != -1) {
      _events[idx] = _events[idx].copyWith(status: status);
    }
  }
}
