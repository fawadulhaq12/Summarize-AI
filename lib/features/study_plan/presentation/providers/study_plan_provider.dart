import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../documents/domain/models/upload_file_info.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../data/repositories/api_study_plan_repository.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/models/study_recommendation.dart';
import '../../domain/repositories/study_plan_repository.dart';
import '../../domain/services/study_reminders.dart';
import '../../domain/services/study_schedule_rules.dart';
import 'study_schedule_clock.dart';

final studyPlanRepositoryProvider = Provider<StudyPlanRepository>((ref) {
  return ref.watch(studyPlanApiProvider);
});

final studyPlanApiProvider = Provider<ApiStudyPlanRepository>(
  (ref) => ApiStudyPlanRepository(ref.watch(dioClientProvider)),
);

final studyCapacityPreferencesProvider = FutureProvider.autoDispose<Map<String, dynamic>?>((ref) async {
  final owner = ref.watch(authNotifierProvider.select((state) => state.valueOrNull?.id));
  if (owner == null || ref.watch(studyPlanRepositoryProvider) is! ApiStudyPlanRepository) return null;
  final api = ref.watch(studyPlanApiProvider);
  final zone = await ref.watch(studyRecommendationTimezoneProvider)();
  final preferences = await api.deliveryPreferences();
  return preferences['timezone'] == zone ? preferences : null;
});

typedef StudyRecommendationKey = ({String sourceId, LearningMode mode});

final studyRecommendationTimezoneProvider = Provider<Future<String> Function()>(
  (ref) => StudyReminders.timezone,
);

final studyRecommendationProvider = FutureProvider.autoDispose
    .family<StudyRecommendation, StudyRecommendationKey>((ref, key) async {
      final api = ref.watch(studyPlanApiProvider);
      final timezone = await ref.watch(studyRecommendationTimezoneProvider)();
      return api.recommend(key.sourceId, key.mode, timezone);
    });

final configuredStudyRecommendationProvider = FutureProvider.autoDispose.family<StudyRecommendation, ({StudyRecommendationKey key, String settings})>((ref, input) async {
  final api = ref.watch(studyPlanApiProvider);
  final timezone = await ref.watch(studyRecommendationTimezoneProvider)();
  return api.recommend(input.key.sourceId, input.key.mode, timezone,
      preferences: Map<String, dynamic>.from(jsonDecode(input.settings) as Map));
});

String _planId() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}

// Setup Notifier
class StudyPlanSetupNotifier extends StateNotifier<StudyPlanModel> {
  final Ref _ref;
  bool _editing = false;
  bool _saving = false;
  List<DateTime> _savedSchedule = const [];

  List<DateTime> get savedSchedule => _savedSchedule;

  StudyPlanSetupNotifier(this._ref, String? documentId)
    : super(StudyPlanModel(
        id: _planId(),
        maxNotifications: 3,
        availableTopics: const [],
        selectedTopics: const {},
      ));

  Future<void> loadPlan(String id) async {
    final loaded = await _ref.read(studyPlanApiProvider).getPlan(id);
    if (!mounted) return;
    _editing = true;
    state = loaded;
  }

  Future<void> prepareSource({UploadFileInfo? file, String? documentId, String? summaryId}) async {
    final repository = _ref.read(studyPlanRepositoryProvider);
    if (repository is! ApiStudyPlanRepository && documentId != null) {
      final existing = await repository.getStudyPlanForDocument(documentId);
      if (existing != null && mounted) {
        state = existing;
        return;
      }
    }
    final source = await _ref.read(studyPlanApiProvider).prepare(
      file: file, documentId: documentId, summaryId: summaryId,
    );
    if (!mounted) return;
    setDocument(
      id: source.id,
      title: source.title,
      fileName: file?.name ?? source.title,
      fileSize: file?.sizeBytes,
      wordCount: source.words,
      topics: source.topicIds.keys.toList(),
    );
    state = state.copyWith(topicIds: source.topicIds, topicRequirements: source.topicRequirements, topicWordCounts: source.topicWordCounts);
    _ref.invalidate(documentsNotifierProvider);
    _ref.invalidate(documentDetailsProvider(source.id));
  }

  void selectContentType(LearningMode mode) {
    if (state.contentType == mode) return;
    const defaults = StudyPlanModel(id: '');
    state = state.copyWith(
      contentType: mode,
      quizQuestionCount: defaults.quizQuestionCount,
      quizDifficulty: defaults.quizDifficulty,
      difficultyLocked: defaults.difficultyLocked,
      quizQuestionType: defaults.quizQuestionType,
      flashcardCount: defaults.flashcardCount,
      summaryLength: defaults.summaryLength,
      keyPointCount: defaults.keyPointCount,
      selectedTopics: state.availableTopics.toSet(),
    );
  }

  void setDate(DateTime? date) {
    if (date != null) setDateRange(date, date);
  }

  bool applyRecommendation(StudyRecommendation recommendation) {
    final schedule = recommendation.schedule;
    if (schedule == null || recommendation.sourceId != state.documentId ||
        recommendation.contentType != state.contentType) {
      return false;
    }
    final candidate = schedule.populate(state);
    final preview = currentStudySchedule(_ref).preview(candidate);
    if (preview.error != null || !listEquals(preview.timestamps, schedule.timestamps)) {
      return false;
    }
    state = candidate;
    return true;
  }

  void setDateRange(DateTime? start, DateTime? end) {
    final rules = currentStudySchedule(_ref);
    if ((start != null && !rules.allowsDate(start)) ||
        (end != null && !rules.allowsDate(end))) {
      return;
    }
    final applicable = StudyPlanModel.weekdaysInRange(start, end);
    final previous = state.applicableWeekdays;
    final selected = applicable.where((day) => !previous.contains(day) || state.weekdays.contains(day)).toSet();
    state = state.copyWith(
      startDate: start == null ? null : StudyScheduleRules.day(start),
      endDate: end == null ? null : StudyScheduleRules.day(end),
      clearEndDate: end == null,
      date: start == null ? null : StudyScheduleRules.day(start),
      weekdays: applicable.isEmpty ? state.weekdays : selected.isEmpty ? applicable : selected,
      confirmedSlots: const [],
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
      clearDocument: true,
      availableTopics: const [],
      selectedTopics: const {},
      topicIds: const {},
    );
  }

  void toggleWeekday(int day) {
    if (!state.applicableWeekdays.contains(day)) return;
    final days = {...state.weekdays};
    if (days.length == 1 && days.contains(day)) return;
    if (!days.remove(day)) days.add(day);
    state = state.copyWith(weekdays: days, confirmedSlots: const []);
  }

  void setIntervalMinutes(int minutes) {
    if (state.customIntervalUnit == null && state.intervalMinutes == minutes) return;
    state = state.copyWith(intervalMinutes: minutes, confirmedSlots: const []);
  }

  void selectCustomInterval() {
    if (state.customIntervalUnit != null) return;
    setCustomIntervalUnit(StudyIntervalUnit.minutes);
  }

  void setCustomIntervalUnit(StudyIntervalUnit unit) {
    if (state.customIntervalUnit == unit) return;
    state = state.copyWith(customIntervalUnit: unit, confirmedSlots: const []);
  }

  void setCustomIntervalInput(String input) {
    state = state.copyWith(customIntervalInput: input, confirmedSlots: const []);
  }

  void setMaxNotifications(int count) {
    state = state.copyWith(maxNotifications: count, confirmedSlots: const []);
  }

  void setNotificationCountInput(String input) {
    state = state.copyWith(notificationCountInput: input, confirmedSlots: const []);
  }

  void confirmAvailableSessions(List<int> displayedSlots) {
    final preview = currentStudySchedule(_ref).preview(state, checkQuantity: false);
    if (preview.error == null && listEquals(preview.timestamps, displayedSlots)) {
      state = state.copyWith(confirmedSlots: List.unmodifiable(displayedSlots));
    }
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
      confirmedSlots: const [],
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

  void setDifficultyLocked(bool locked) {
    state = state.copyWith(difficultyLocked: locked);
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

  Future<bool> savePlan({void Function(StudySaveStage)? onStage}) async {
    if (_saving || state.contentType == null) return false;
    final repo = _ref.read(studyPlanRepositoryProvider);
    final config = state;
    _saving = true;
    try {
      final rules = currentStudySchedule(_ref);
      final issue = rules.windowError(config);
      if (issue != null) throw StudyPlanRequestException(issue);
      if (repo is ApiStudyPlanRepository) {
        if (config.documentId == null || config.weekdays.isEmpty ||
            config.selectedTopics.isEmpty ||
            !config.selectedTopics.every(config.topicIds.containsKey) ||
            config.effectiveStartDate == null || config.effectiveEndDate == null) {
          throw Exception('Prepare the original document and complete all required settings.');
        }
        final zone = await StudyReminders.timezone();
        if (!mounted) return false;
        final rules = currentStudySchedule(_ref);
        final issue = rules.dateError(config) ?? rules.windowError(config);
        if (issue != null) throw StudyPlanRequestException(issue);
        _savedSchedule = await repo.submit(
          config,
          zone,
          editing: _editing,
          deviceTime: rules.now,
          onStage: onStage,
          shouldPoll: () => mounted,
        );
        _editing = true;
      } else {
        onStage?.call(StudySaveStage.saving);
        await repo.saveStudyPlan(config);
      }
      if (mounted) {
        _ref.invalidate(calendarEventsProvider);
        _ref.invalidate(documentsNotifierProvider);
        if (config.documentId != null) {
          _ref.invalidate(documentDetailsProvider(config.documentId!));
        }
      }
      return true;
    } finally {
      _saving = false;
    }
  }
}

final studyPlanSetupNotifierProvider =
    StateNotifierProvider.autoDispose.family<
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
  final repo = ref.watch(studyPlanRepositoryProvider);
  if (repo is ApiStudyPlanRepository &&
      ref.watch(authNotifierProvider.select((state) => state.valueOrNull?.id)) == null) {
    return [];
  }
  return repo.getReviewEvents();
});
