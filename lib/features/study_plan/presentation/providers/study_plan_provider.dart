import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/mock_study_plan_repository.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/repositories/study_plan_repository.dart';

final studyPlanRepositoryProvider = Provider<StudyPlanRepository>((ref) {
  return MockStudyPlanRepository();
});

// Setup Notifier
class StudyPlanSetupNotifier extends StateNotifier<StudyPlanModel> {
  final Ref _ref;
  final String _documentId;

  StudyPlanSetupNotifier(this._ref, this._documentId, String documentTitle)
    : super(
        StudyPlanModel(
          id: 'plan-${DateTime.now().millisecondsSinceEpoch}',
          documentId: _documentId,
          documentTitle: documentTitle,
          startDate: DateTime.now(),
        ),
      ) {
    _loadExistingPlan();
  }

  Future<void> _loadExistingPlan() async {
    final repo = _ref.read(studyPlanRepositoryProvider);
    final existing = await repo.getStudyPlanForDocument(_documentId);
    if (existing != null) {
      state = existing;
    }
  }

  void setLearningMode(LearningMode mode) {
    state = state.copyWith(learningMode: mode);
  }

  void setDailyReminders(int count) {
    state = state.copyWith(dailyReminderCount: count);
  }

  void setMinIntervalMinutes(int minutes) {
    state = state.copyWith(minIntervalMinutes: minutes);
  }

  void setActiveHours({
    required int startHour,
    required int startMinute,
    required int endHour,
    required int endMinute,
  }) {
    state = state.copyWith(
      activeStartHour: startHour,
      activeStartMinute: startMinute,
      activeEndHour: endHour,
      activeEndMinute: endMinute,
    );
  }

  void setDateRange({
    required DateTime start,
    DateTime? end,
    required bool isOngoing,
  }) {
    state = state.copyWith(
      startDate: start,
      endDate: end,
      isOngoing: isOngoing,
    );
  }

  void setNotificationsEnabled(bool enabled) {
    state = state.copyWith(notificationsEnabled: enabled);
  }

  Future<bool> savePlan() async {
    if (!state.isScheduleValid) return false;
    final repo = _ref.read(studyPlanRepositoryProvider);
    await repo.saveStudyPlan(state);
    _ref.invalidate(calendarEventsProvider);
    return true;
  }
}

final studyPlanSetupNotifierProvider =
    StateNotifierProvider.family<
      StudyPlanSetupNotifier,
      StudyPlanModel,
      (String, String)
    >((ref, args) {
      return StudyPlanSetupNotifier(ref, args.$1, args.$2);
    });

// Calendar State & Notifier
class CalendarViewState {
  final bool isWeeklyView;
  final DateTime selectedDate;
  final ReviewSessionStatus? statusFilter;

  const CalendarViewState({
    this.isWeeklyView = true,
    required this.selectedDate,
    this.statusFilter,
  });

  CalendarViewState copyWith({
    bool? isWeeklyView,
    DateTime? selectedDate,
    ReviewSessionStatus? Function()? statusFilter,
  }) {
    return CalendarViewState(
      isWeeklyView: isWeeklyView ?? this.isWeeklyView,
      selectedDate: selectedDate ?? this.selectedDate,
      statusFilter: statusFilter != null ? statusFilter() : this.statusFilter,
    );
  }
}

class CalendarViewNotifier extends StateNotifier<CalendarViewState> {
  CalendarViewNotifier()
    : super(
        CalendarViewState(
          isWeeklyView: true,
          selectedDate: DateTime(
            DateTime.now().year,
            DateTime.now().month,
            DateTime.now().day,
          ),
        ),
      );

  void toggleView() {
    state = state.copyWith(isWeeklyView: !state.isWeeklyView);
  }

  void selectDate(DateTime date) {
    state = state.copyWith(
      selectedDate: DateTime(date.year, date.month, date.day),
    );
  }

  void setStatusFilter(ReviewSessionStatus? filter) {
    state = state.copyWith(statusFilter: () => filter);
  }
}

final calendarViewNotifierProvider =
    StateNotifierProvider<CalendarViewNotifier, CalendarViewState>((ref) {
      return CalendarViewNotifier();
    });

final calendarEventsProvider = FutureProvider<List<ReviewEventModel>>((
  ref,
) async {
  final repo = ref.read(studyPlanRepositoryProvider);
  return repo.getReviewEvents();
});
