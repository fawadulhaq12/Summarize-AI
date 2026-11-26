import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../documents/domain/models/upload_file_info.dart';
import '../../data/repositories/mock_study_plan_repository.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/repositories/study_plan_repository.dart';

import '../../../documents/presentation/providers/documents_provider.dart';

final studyPlanRepositoryProvider = Provider<StudyPlanRepository>((ref) {
  return MockStudyPlanRepository();
});

// Setup Notifier
class StudyPlanSetupNotifier extends StateNotifier<StudyPlanModel> {
  final Ref _ref;
  final String? _documentId;

  StudyPlanSetupNotifier(this._ref, this._documentId)
    : super(
        StudyPlanModel(
          id: 'plan-${DateTime.now().millisecondsSinceEpoch}',
        ),
      ) {
    if (_documentId != null) {
      _loadExistingPlan();
    }
  }

  Future<void> _loadExistingPlan() async {
    final repo = _ref.read(studyPlanRepositoryProvider);
    final existing = await repo.getStudyPlanForDocument(_documentId!);
    if (existing != null) {
      state = existing;
      return;
    }

    try {
      final docRepo = _ref.read(documentsRepositoryProvider);
      final docs = await docRepo.getDocuments();
      final doc = docs.where((d) => d.id == _documentId).firstOrNull;
      if (doc != null) {
        final words = doc.extractedText?.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
        setDocument(
          id: doc.id,
          title: doc.title,
          fileName: doc.title,
          fileSize: doc.sizeBytes,
          pageCount: doc.pageCount,
          wordCount: words,
        );
      }
    } catch (_) {}
  }

  void toggleLearningMode(LearningMode mode) {
    final current = Set<LearningMode>.from(state.learningModes);
    if (current.contains(mode)) {
      current.remove(mode);
    } else {
      current.add(mode);
    }
    state = state.copyWith(learningModes: current);
  }

  void setDate(DateTime? date) {
    state = state.copyWith(
      date: date,
      startDate: date,
      endDate: date,
    );
  }

  void setDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(
      startDate: start,
      endDate: end,
      clearEndDate: end == null,
      date: start,
    );
  }

  void setDocument({
    String? id,
    String? title,
    String? fileName,
    int? fileSize,
    List<String>? topics,
    int? wordCount,
    int? pageCount,
  }) {
    final effectiveTopics = topics ??
        UploadFileInfo.fromSelection(
          name: fileName ?? title ?? 'Study Material',
          sizeBytes: fileSize ?? 1024,
        ).extractedTopics;

    state = state.copyWith(
      documentId: id,
      documentTitle: title,
      fileName: fileName,
      fileSize: fileSize,
      wordCount: wordCount,
      pageCount: pageCount,
      availableTopics: effectiveTopics,
      selectedTopics: Set<String>.from(effectiveTopics),
    );
  }

  void clearDocument() {
    state = state.copyWith(
      documentId: null,
      documentTitle: null,
      fileName: null,
      fileSize: null,
      wordCount: null,
      pageCount: null,
    );
  }

  void setIntervalMinutes(int minutes) {
    state = state.copyWith(intervalMinutes: minutes);
  }

  void setMaxNotifications(int count) {
    state = state.copyWith(maxNotifications: count);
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

  void setNotificationsEnabled(bool enabled) {
    state = state.copyWith(notificationsEnabled: enabled);
  }

  void setFlashcardCount(int count) {
    state = state.copyWith(flashcardCount: count);
  }

  void toggleTopic(String topic) {
    final current = Set<String>.from(state.selectedTopics);
    if (current.contains(topic)) {
      current.remove(topic);
    } else {
      current.add(topic);
    }
    state = state.copyWith(selectedTopics: current);
  }

  void selectAllTopics(List<String> allTopics) {
    state = state.copyWith(selectedTopics: Set<String>.from(allTopics));
  }
  
  void clearAllTopics() {
    state = state.copyWith(selectedTopics: {});
  }

  void setQuizQuestionCount(int count) {
    state = state.copyWith(quizQuestionCount: count);
  }

  void setQuizDifficulty(String difficulty) {
    state = state.copyWith(quizDifficulty: difficulty);
  }

  void setQuizQuestionType(String type) {
    state = state.copyWith(quizQuestionType: type);
  }

  void setSummaryLength(String length) {
    state = state.copyWith(summaryLength: length);
  }

  void setKeyPointCount(int count) {
    state = state.copyWith(keyPointCount: count);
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
      String?
    >((ref, documentId) {
      return StudyPlanSetupNotifier(ref, documentId);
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
