import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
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
      final cancelToken = CancelToken();
      ref.onDispose(cancelToken.cancel);
      final timezone = await ref.watch(studyRecommendationTimezoneProvider)();
      return api.recommend(key.sourceId, key.mode, timezone,
          cancelToken: cancelToken);
    });

final configuredStudyRecommendationProvider = FutureProvider.autoDispose.family<StudyRecommendation, ({StudyRecommendationKey key, String settings})>((ref, input) async {
  final api = ref.watch(studyPlanApiProvider);
  final cancelToken = CancelToken();
  ref.onDispose(cancelToken.cancel);
  final timezone = await ref.watch(studyRecommendationTimezoneProvider)();
  return api.recommend(input.key.sourceId, input.key.mode, timezone,
      preferences: Map<String, dynamic>.from(jsonDecode(input.settings) as Map),
      cancelToken: cancelToken);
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
  StudyPlanModel? _originalPlan;
  bool _saving = false;
  bool _creationUnconfirmed = false;
  String? _submissionOwner;
  bool get creationUnconfirmed => _creationUnconfirmed;
  List<DateTime> _savedSchedule = const [];

  List<DateTime> get savedSchedule => _savedSchedule;

  bool get remindersOnlyChanged {
    final original = _originalPlan;
    if (original == null || original.notificationsEnabled == state.notificationsEnabled) return false;
    final a = original;
    final b = state;
    return a.documentId == b.documentId && a.contentType == b.contentType &&
        a.effectiveStartDate == b.effectiveStartDate && a.effectiveEndDate == b.effectiveEndDate &&
        setEquals(a.weekdays, b.weekdays) && setEquals(a.selectedTopics, b.selectedTopics) &&
        a.activeStartHour == b.activeStartHour && a.activeStartMinute == b.activeStartMinute &&
        a.activeEndHour == b.activeEndHour && a.activeEndMinute == b.activeEndMinute &&
        a.intervalMinutes == b.intervalMinutes && a.customIntervalUnit == b.customIntervalUnit &&
        a.maxNotifications == b.maxNotifications && a.quizQuestionCount == b.quizQuestionCount &&
        a.quizDifficulty == b.quizDifficulty && a.difficultyLocked == b.difficultyLocked &&
        a.quizQuestionType == b.quizQuestionType && a.flashcardCount == b.flashcardCount &&
        a.summaryLength == b.summaryLength && a.keyPointCount == b.keyPointCount;
  }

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
    _originalPlan = loaded;
    state = loaded;
  }

  Future<void> prepareSource({
    UploadFileInfo? file,
    String? documentId,
    String? summaryId,
    void Function(int sent, int total)? onSendProgress,
  }) async {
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
      onSendProgress: onSendProgress,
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
    state = state.copyWith(topicIds: source.topicIds, topicRequirements: source.topicRequirements, topicWordCounts: source.topicWordCounts, topicDistinctItems: source.topicDistinctItems, topicEvidence: source.topicEvidence);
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
        (end != null && !rules.allowsDate(end)) ||
        (start != null && end != null &&
            StudyScheduleRules.day(end).isBefore(StudyScheduleRules.day(start)))) {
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

  void selectAllStudyDays() {
    final days = state.applicableWeekdays;
    if (days.isEmpty || setEquals(days, state.weekdays)) return;
    state = state.copyWith(weekdays: days, confirmedSlots: const []);
  }

  void setIntervalMinutes(int minutes) {
    if (state.customIntervalUnit == null && state.intervalMinutes == minutes) return;
    state = state.copyWith(intervalMinutes: minutes, confirmedSlots: const []);
  }

  void setCustomInterval(StudyIntervalUnit unit, String input) {
    if (state.customIntervalUnit == unit && state.customIntervalInput == input) {
      return;
    }
    state = state.copyWith(
      customIntervalUnit: unit,
      customIntervalInput: input,
      confirmedSlots: const [],
    );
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

  Future<void> warmFirstSession({CancelToken? cancelToken}) async {
    final repo = _ref.read(studyPlanRepositoryProvider);
    final draft = state;
    if (_editing || repo is! ApiStudyPlanRepository || draft.documentId == null ||
        draft.selectedTopics.isEmpty || !draft.selectedTopics.every(draft.topicIds.containsKey)) {
      return;
    }
    final rules = currentStudySchedule(_ref);
    final preview = rules.preview(draft);
    if (preview.error != null || preview.sessionCount < 2 ||
        preview.slots.first.isAfter(rules.now.add(const Duration(minutes: 3)))) {
      return;
    }
    try {
      final timezone = await StudyReminders.timezone();
      if (mounted && identical(draft, state) && cancelToken?.isCancelled != true) {
        await repo.warmFirstSession(draft, timezone, cancelToken: cancelToken);
      }
    } on Exception catch (error) {
      debugPrint('Study preview preparation deferred: ${error.runtimeType}');
    }
  }

  Future<bool> savePlan({void Function(StudySaveStage)? onStage}) async {
    if (_saving || state.contentType == null) return false;
    final repo = _ref.read(studyPlanRepositoryProvider);
    final config = state;
    _saving = true;
    final owner = _ref.read(authNotifierProvider).valueOrNull?.id;
    void publishReceipt(List<ReviewEventModel> events) {
      if (mounted && owner != null && _ref.read(authNotifierProvider).valueOrNull?.id == owner) {
        _ref.read(_savedPlanReceiptProvider(owner).notifier).state =
            (events: events, expires: DateTime.now().add(const Duration(seconds: 20)));
      }
    }
    try {
      if (_creationUnconfirmed && repo is ApiStudyPlanRepository) {
        if (owner != _submissionOwner) throw const StudyPlanAuthException();
        final events = await repo.reconcileCreation(config.id);
        if (!mounted) return false;
        _creationUnconfirmed = false;
        if (events != null) {
          _savedSchedule = events.map((event) => event.scheduledDateTime).toList();
          _editing = true;
          publishReceipt(events);
          _ref.invalidate(calendarEventsProvider);
          return true;
        }
      }
      if (remindersOnlyChanged && repo is ApiStudyPlanRepository) {
        onStage?.call(StudySaveStage.updating);
        _savedSchedule = await repo.setPlanReminders(config.id, config.notificationsEnabled);
        if (mounted) {
          _originalPlan = config;
          _ref.invalidate(calendarEventsProvider);
        }
        return true;
      }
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
        final preview = rules.preview(config);
        final issue = preview.error ?? (preview.needsConfirmation(config)
            ? 'The available reminders changed. Review and confirm the schedule in Step 5.'
            : null);
        if (issue != null) throw StudyPlanRequestException(issue);
        _savedSchedule = await repo.submit(
          config.copyWith(confirmedSlots: preview.timestamps),
          zone,
          editing: _editing,
          deviceTime: rules.now,
          onStage: onStage,
          onPersisted: publishReceipt,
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
    } on StudyPlanUnconfirmedException {
      _creationUnconfirmed = true;
      _submissionOwner = owner;
      rethrow;
    } on StudyPlanCreationFailedException {
      _creationUnconfirmed = false;
      rethrow;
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

// Only a completion acknowledged by the server can enter this account-scoped cache.
final confirmedStudyCompletionsProvider = StateProvider.family<Set<String>, String?>((ref, owner) => const {});

final _savedPlanReceiptProvider = StateProvider.family<({List<ReviewEventModel> events, DateTime expires})?, String>(
  (ref, owner) => null,
);

final calendarEventsProvider = FutureProvider<List<ReviewEventModel>>((
  ref,
) async {
  final repo = ref.watch(studyPlanRepositoryProvider);
  if (repo is ApiStudyPlanRepository &&
      ref.watch(authNotifierProvider.select((state) => state.valueOrNull?.id)) == null) {
    return [];
  }
  if (repo is ApiStudyPlanRepository) {
    final cancelToken = CancelToken();
    ref.onDispose(cancelToken.cancel);
    return repo.getReviewEvents(cancelToken: cancelToken);
  }
  return repo.getReviewEvents();
});

final syncedStudyEventsProvider = Provider<AsyncValue<List<ReviewEventModel>>>((ref) {
  final owner = ref.watch(authNotifierProvider.select((auth) => auth.valueOrNull?.id));
  final confirmed = ref.watch(confirmedStudyCompletionsProvider(owner));
  final calendar = ref.watch(calendarEventsProvider);
  final receipt = owner == null ? null : ref.watch(_savedPlanReceiptProvider(owner));
  final visible = calendar.isLoading && receipt != null && receipt.expires.isAfter(DateTime.now())
      ? AsyncData([...receipt.events, ...?calendar.valueOrNull])
      : calendar;
  return visible.whenData((events) {
    final sessions = <String, ReviewEventModel>{};
    for (final event in events) {
      final key = event.sessionKey;
      if (sessions[key]?.status == ReviewSessionStatus.completed) continue;
      final canComplete = event.planStatus != 'deleted' && event.status != ReviewSessionStatus.cancelled;
      sessions[key] = canComplete && confirmed.contains(key)
          ? event.copyWith(status: ReviewSessionStatus.completed)
          : event;
    }
    return sessions.values.toList(growable: false);
  });
});
