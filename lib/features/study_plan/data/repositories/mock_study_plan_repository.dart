import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_plan_model.dart';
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
      learningModes: {LearningMode.quiz, LearningMode.flashcards},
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

    final start = plan.effectiveStartDate ?? DateTime.now();
    final totalDays = plan.totalDays;
    final topics = plan.selectedTopics.isNotEmpty
        ? plan.selectedTopics.toList()
        : (plan.availableTopics.isNotEmpty
            ? plan.availableTopics
            : ['Core Concepts']);
    final modes = plan.learningModes.isNotEmpty
        ? plan.learningModes.toList()
        : [LearningMode.quiz];

    // Remove any previously scheduled future events for this document to avoid duplicates
    final today = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    _events.removeWhere((e) =>
        e.documentId == plan.documentId &&
        !e.scheduledDateTime.isBefore(today));

    // Distribute study material across each day of the study period
    for (int dayIndex = 0; dayIndex < totalDays; dayIndex++) {
      final date = DateTime(start.year, start.month, start.day).add(Duration(days: dayIndex));
      final topicIndex = dayIndex % topics.length;
      final topic = topics[topicIndex];

      // Schedule sessions across daily active window
      final dailyEventsCount = plan.maxNotifications.clamp(1, 3);
      final windowMins = plan.activeWindowMinutes > 0 ? plan.activeWindowMinutes : 300;
      final stepMins = (windowMins / (dailyEventsCount + 1)).round();

      for (int slot = 0; slot < dailyEventsCount; slot++) {
        final slotOffsetMins = stepMins * (slot + 1);
        final startTotalMins = plan.activeStartHour * 60 + plan.activeStartMinute + slotOffsetMins;
        final hour = (startTotalMins ~/ 60).clamp(0, 23);
        final minute = startTotalMins % 60;

        final mode = modes[(dayIndex + slot) % modes.length];

        _events.add(
          ReviewEventModel(
            id: 'rev-${plan.id}-d$dayIndex-s$slot-${DateTime.now().millisecondsSinceEpoch}',
            planId: plan.id,
            documentId: plan.documentId ?? '',
            documentTitle: '${plan.documentTitle ?? "Document"} • $topic',
            mode: mode,
            scheduledDateTime: DateTime(
              date.year,
              date.month,
              date.day,
              hour,
              minute,
            ),
            status: ReviewSessionStatus.scheduled,
          ),
        );
      }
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
