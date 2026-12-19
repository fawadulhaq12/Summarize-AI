import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/request_failure_message.dart';
import '../../../documents/domain/models/upload_file_info.dart';
import '../../../notifications/domain/entities/notification_entity.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/services/study_reminders.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/models/study_recommendation.dart';
import '../../domain/repositories/study_plan_repository.dart';
import '../../domain/services/study_schedule_rules.dart';

enum StudySaveStage {
  validating,
  pending,
  preparing,
  organizing,
  saving,
  updating,
  scheduling,
}

class StudyPlanAuthException implements Exception {
  const StudyPlanAuthException();

  @override
  String toString() =>
      'Your session expired. Sign in again to open this study material.';
}

class StudyPlanRequestException implements Exception {
  const StudyPlanRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}

class StudySource {
  final String id;
  final String title;
  final int words;
  final Map<String, String> topicIds;
  final Map<String, int> topicRequirements;
  final Map<String, int> topicWordCounts;

  StudySource(Map<String, dynamic> json)
    : id = json['id'] as String,
      title = json['title'] as String,
      words = json['word_count'] as int,
      topicIds = {
        for (final topic in json['topics'] as List)
          topic['label'] as String: topic['id'] as String,
      },
      topicRequirements = {
        for (final topic in json['topics'] as List)
          topic['label'] as String: (topic['required_units'] as int?) ?? 1,
      },
      topicWordCounts = {
        for (final topic in json['topics'] as List)
          if (topic['word_count'] is int) topic['label'] as String: topic['word_count'] as int,
      };
}

class ApiStudyPlanRepository implements StudyPlanRepository {
  ApiStudyPlanRepository(DioClient client) : _dio = client.dio;
  final Dio _dio;
  static const _path = '/study-plans';

  Future<T> _request<T>(
    Future<T> Function() send, {
    bool preparingSource = false,
  }) async {
    try {
      return await send();
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401) throw const StudyPlanAuthException();
      final data = error.response?.data;
      final detail = data is Map ? data['detail'] : null;
      if (status == 503 &&
          detail == 'Study-plan storage is unavailable. Please try again.') {
        throw const StudyPlanRequestException(
          'Study Planner couldn’t access saved study data. Please try again.',
        );
      }
      if (status == 403 ||
          status == 429 ||
          (status != null && status >= 500 && !preparingSource)) {
        throw StudyPlanRequestException(
          requestFailureMessage(error, 'Study Planner'),
        );
      }
      if (preparingSource && status != null && status >= 500) {
        throw const StudyPlanRequestException(
          'Study Planner is temporarily unavailable. Please try again.',
        );
      }
      if (preparingSource && detail is List) {
        throw const StudyPlanRequestException(
          'We couldn’t open that study material. Select the original file and try again.',
        );
      }
      if (detail is String) throw StudyPlanRequestException(detail);
      if (detail is List) {
        throw StudyPlanRequestException(
          detail.whereType<Map>().map((item) => item['msg']).join('\n'),
        );
      }
      throw StudyPlanRequestException(
        requestFailureMessage(error, 'Study Planner'),
      );
    }
  }

  Future<StudySource> prepare({
    UploadFileInfo? file,
    String? documentId,
    String? summaryId,
    String? text,
  }) async {
    final data = FormData.fromMap({
      if (file?.bytes != null)
        'file': MultipartFile.fromBytes(file!.bytes!, filename: file.name),
      if (documentId != null) 'document_id': documentId,
      if (summaryId != null) 'summary_id': summaryId,
      if (text != null) 'raw_text': text,
    });
    final response = await _request(
      () => _dio.post('$_path/sources', data: data),
      preparingSource: true,
    );
    return StudySource(Map<String, dynamic>.from(response.data as Map));
  }

  Future<StudyPlanModel> getPlan(String id) async {
    final response = await _request(() => _dio.get('$_path/$id'));
    final plan = response.data as Map;
    final config = plan['config'] as Map;
    final sourceResponse = await _request(
      () => _dio.get('$_path/sources/${config['source_id']}'),
    );
    final source = StudySource(
      Map<String, dynamic>.from(sourceResponse.data as Map),
    );
    final start = config['window_start'] as int;
    final end = config['window_end'] as int;
    final interval = config['interval'] as int;
    final intervalUnit = switch (config['interval_unit']) {
      'hours' => StudyIntervalUnit.hours,
      'minutes' => StudyIntervalUnit.minutes,
      _ =>
        StudyScheduleRules.intervalOptions.contains(interval)
            ? null
            : StudyIntervalUnit.minutes,
    };
    return StudyPlanModel(
      id: id,
      documentId: source.id,
      documentTitle: source.title,
      fileName: source.title,
      wordCount: source.words,
      contentType: _storedContentType(config),
      startDate: DateTime.parse(config['start_date'] as String),
      endDate: DateTime.parse(config['end_date'] as String),
      weekdays: Set<int>.from(config['weekdays'] as List),
      activeStartHour: start ~/ 60,
      activeStartMinute: start % 60,
      activeEndHour: end ~/ 60,
      activeEndMinute: end % 60,
      intervalMinutes: interval,
      customIntervalUnit: intervalUnit,
      customIntervalInput: intervalUnit == null
          ? ''
          : '${interval ~/ intervalUnit.minutesPerUnit}',
      maxNotifications: config['frequency'] as int,
      notificationsEnabled: config['reminders'] as bool,
      availableTopics: source.topicIds.keys.toList(),
      selectedTopics: source.topicIds.entries
          .where((entry) => (config['topics'] as List).contains(entry.value))
          .map((entry) => entry.key)
          .toSet(),
      topicIds: source.topicIds,
      topicRequirements: source.topicRequirements,
      topicWordCounts: source.topicWordCounts,
      quizQuestionCount: config['quiz_count'] as int,
      quizDifficulty: config['quiz_difficulty'] as String,
      difficultyLocked: config['difficulty_locked'] as bool? ?? false,
      quizQuestionType: config['quiz_type'] as String,
      flashcardCount: config['flashcard_count'] as int,
      summaryLength: config['summary_length'] as String,
      keyPointCount: config['key_point_count'] as int,
    );
  }

  Future<StudyRecommendation> recommend(
    String sourceId,
    LearningMode mode,
    String timezone, {Map<String, dynamic>? preferences}) async {
    final response = await _request(
      () => _dio.post(
        '$_path/sources/$sourceId/recommendation',
        data: {'content_type': mode.name, 'timezone': timezone, if (preferences != null) 'preferences': preferences},
        options: Options(receiveTimeout: const Duration(seconds: 40)),
      ),
    );
    return StudyRecommendation.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  static String _date(DateTime date) => date.toIso8601String().split('T').first;

  static LearningMode? _storedContentType(Map config) {
    final legacy = config['modes'];
    final name =
        config['content_type'] ??
        (legacy is List && legacy.length == 1 ? legacy.single : null);
    return LearningMode.values.where((mode) => mode.name == name).firstOrNull;
  }

  Future<List<DateTime>> submit(
    StudyPlanModel plan,
    String timezone, {
    bool editing = false,
    DateTime? deviceTime,
    ValueChanged<StudySaveStage>? onStage,
    bool Function()? shouldPoll,
  }) async {
    final contentType = plan.contentType;
    if (contentType == null) throw StateError('Select one learning format.');
    final data = {
      if (!editing) 'id': plan.id,
      'source_id': plan.documentId,
      'content_type': contentType.name,
      'weekdays': plan.weekdays.toList(),
      'start_date': _date(plan.effectiveStartDate!),
      'end_date': _date(plan.effectiveEndDate!),
      'timezone': timezone,
      if (deviceTime != null)
        'device_time': deviceTime.toUtc().toIso8601String(),
      'window_start': plan.activeStartHour * 60 + plan.activeStartMinute,
      'window_end': plan.activeEndHour * 60 + plan.activeEndMinute,
      'interval': plan.intervalMinutes,
      if (plan.customIntervalUnit case final unit?) 'interval_unit': unit.name,
      'frequency': plan.maxNotifications,
      if (plan.confirmedSlots.isNotEmpty)
        'confirmed_slots': plan.confirmedSlots,
      'reminders': plan.notificationsEnabled,
      'topics': plan.selectedTopics
          .map((topic) => plan.topicIds[topic]!)
          .toList(),
      if (contentType == LearningMode.quiz) ...{
        'quiz_count': plan.quizQuestionCount,
        'quiz_difficulty': plan.quizDifficulty,
        if (plan.difficultyLocked) 'difficulty_locked': true,
        'quiz_type': plan.quizQuestionType,
      },
      if (contentType == LearningMode.flashcards)
        'flashcard_count': plan.flashcardCount,
      if (contentType == LearningMode.summary)
        'summary_length': plan.summaryLength,
      if (contentType == LearningMode.keyPoints)
        'key_point_count': plan.keyPointCount,
    };
    final timer = Stopwatch()..start();
    final Map result;
    if (!editing && onStage != null) {
      result = await _createWithProgress(plan.id, data, onStage, shouldPoll);
    } else {
      onStage?.call(editing ? StudySaveStage.updating : StudySaveStage.saving);
      final response = await _request(
        () => _dio.request(
          editing ? '$_path/${plan.id}' : _path,
          data: data,
          options: Options(
            method: editing ? 'PUT' : 'POST',
            receiveTimeout: const Duration(minutes: 3),
          ),
        ),
      );
      result = response.data as Map;
    }
    if (kDebugMode) {
      debugPrint(
        'Study Planner save confirmed in ${timer.elapsedMilliseconds} ms',
      );
    }
    final events = result['events'] as List? ?? const [];
    return [
      for (final event in events)
        if (!editing || event['status'] == 'scheduled')
          DateTime.parse(event['at'] as String),
    ];
  }

  Future<Map> _createWithProgress(
    String id,
    Map<String, dynamic> data,
    ValueChanged<StudySaveStage> onStage,
    bool Function()? shouldPoll,
  ) async {
    const jobs = '$_path/creation-jobs';
    final accepted = await _request(() => _dio.post(jobs, data: data));
    var status = accepted.data as Map;
    final elapsed = Stopwatch()..start();
    var failures = 0;
    StudySaveStage? previous;
    while (true) {
      final stage = switch (status['stage']) {
        'pending' => StudySaveStage.pending,
        'validating' => StudySaveStage.validating,
        'preparing' => StudySaveStage.preparing,
        'organizing' => StudySaveStage.organizing,
        'saving' => StudySaveStage.saving,
        _ => null,
      };
      if (status['stage'] == 'completed' && status['events'] is List) {
        return status;
      }
      if (status['stage'] == 'failed') {
        throw StudyPlanRequestException(
          status['error'] as String? ??
              'We couldn’t prepare your study plan. Please retry.',
        );
      }
      if (stage == null) {
        throw const StudyPlanRequestException(
          'We couldn’t verify the plan status. Please retry.',
        );
      }
      if (stage != previous) {
        onStage(stage);
        previous = stage;
      }
      if (elapsed.elapsed >= const Duration(minutes: 4, seconds: 30)) {
        throw const StudyPlanRequestException(
          'Your study plan is taking longer than expected. Retry to check its status.',
        );
      }
      await Future<void>.delayed(Duration(seconds: failures == 0 ? 1 : 2));
      if (shouldPoll?.call() == false) {
        throw const StudyPlanRequestException(
          'Study plan status checking stopped.',
        );
      }
      status = await _request(() async {
        try {
          final response = await _dio.get('$jobs/$id');
          failures = 0;
          return response.data as Map;
        } on DioException catch (error) {
          if (error.response != null || failures >= 2) rethrow;
          failures++;
          return status;
        }
      });
    }
  }

  Future<void> setStatus(
    String id,
    String status, {
    bool confirmRemaining = false,
  }) async {
    await _request(
      () => _dio.patch(
        '$_path/$id/status',
        data: {'status': status, 'confirm_remaining': confirmRemaining},
      ),
    );
  }

  Future<Map<String, dynamic>> deliveryPreferences() async {
    final response = await _request(
      () => _dio.get('$_path/delivery/preferences'),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> saveDeliveryPreferences(Map<String, dynamic> values) async {
    await _request(() => _dio.put('$_path/delivery/preferences', data: values));
  }

  Future<void> setDeliveryEnabled(bool enabled) async {
    await _request(
      () => _dio.patch(
        '$_path/delivery/preferences/enabled',
        queryParameters: {'enabled': enabled},
      ),
    );
  }

  Future<bool> syncDeliveryTimezone(String timezone, {bool initialEnabled = true}) async {
    final response = await _request(
      () => _dio.patch(
        '$_path/delivery/preferences/timezone',
        queryParameters: {'timezone_id': timezone, 'initial_enabled': initialEnabled},
      ),
    );
    return (response.data as Map)['enabled'] as bool;
  }

  Future<Map<String, dynamic>> learningProgress(
    String timezone, {
    DateTime? date,
  }) async {
    final response = await _request(
      () => _dio.get(
        '$_path/learning/progress',
        queryParameters: {
          'timezone_id': timezone,
          if (date != null) 'day': _date(date),
        },
      ),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<DateTime>> rescheduleOptions(
    String planId,
    String sessionId,
  ) async {
    final response = await _request(
      () => _dio.get('$_path/$planId/sessions/$sessionId/reschedule'),
    );
    return (response.data as List)
        .map((value) => DateTime.parse(value as String).toLocal())
        .toList();
  }

  Future<void> rescheduleSession(
    String planId,
    String sessionId,
    DateTime at,
  ) async {
    await _request(
      () => _dio.post(
        '$_path/$planId/sessions/$sessionId/reschedule',
        data: {'at': at.toUtc().toIso8601String()},
      ),
    );
  }

  Future<List<NotificationEntity>> getHistory() async {
    final response = await _request(() => _dio.get('$_path/history'));
    return (response.data as List)
        .map(
          (row) => NotificationEntity(
            id: '${row['plan_id']}/${row['id']}',
            title:
                '${row['title']} · ${LearningMode.values.byName(row['mode'] as String).label}',
            message:
                '${_historyStatus(row)} · ${row['preview']}${row['original_at'] == null ? '' : '\nOriginally scheduled: ${_localTimestamp(row['original_at'] as String)}'}',
            studyStatus: _historyStatusKey(row),
            studyMode: row['mode'] as String?,
            documentId: row['source_id'] as String?,
            type: NotificationType.study,
            timestamp: DateTime.parse(row['at'] as String).toLocal(),
            isRead: row['read'] as bool,
            actionRoute: row['plan_status'] == 'deleted'
                ? null
                : '/study-plans/${row['plan_id']}/sessions/${row['id']}',
          ),
        )
        .toList();
  }

  String _historyStatus(Map row) {
    final status = _historyStatusKey(row);
    final reason = row['delivery_reason'];
    final label = switch (reason) {
      'quiet_hours' => 'Quiet Hours',
      'daily_limit' => 'Daily limit',
      'disabled' => 'Reminders disabled',
      'fairness' => 'Shared study capacity',
      _ => null,
    };
    final score = row['score'];
    return '${status[0].toUpperCase()}${status.substring(1)}${label == null ? '' : ' ($label)'}${score == null ? '' : ' · $score/${row['out_of']}'}';
  }

  String _historyStatusKey(Map row) {
    final status = row['status'] as String? ?? 'scheduled';
    if (status == 'completed') {
      if (row['mode'] == 'summary') return 'read';
      if (row['mode'] == 'flashcards' || row['mode'] == 'keyPoints') return 'reviewed';
    }
    if (status == 'pending' && row['delivery_state'] == 'reserved') return 'dispatch attempted';
    return status;
  }

  String _localTimestamp(String iso) {
    final date = DateTime.parse(iso).toLocal();
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> markHistoryRead() async {
    await _request(() => _dio.patch('$_path/history'));
  }

  Future<void> updateHistory(String id, {bool hide = false}) async {
    final parts = id.split('/');
    await _request(
      () => _dio.patch(
        '$_path/${parts[0]}/history/${parts[1]}',
        queryParameters: {'hide': hide},
      ),
    );
  }

  Future<Map<String, dynamic>> session(String planId, String sessionId) async {
    final result = await _request(
      () => _dio.get('$_path/$planId/sessions/$sessionId'),
    );
    return Map<String, dynamic>.from(result.data as Map);
  }

  Future<Map<String, dynamic>> progress(
    String planId,
    String sessionId,
    Map<String, dynamic> data,
  ) async {
    final result = await _request(
      () => _dio.put('$_path/$planId/sessions/$sessionId/progress', data: data),
    );
    return Map<String, dynamic>.from(result.data as Map);
  }

  @override
  Future<StudyPlanModel?> getStudyPlanForDocument(String documentId) async =>
      null;

  @override
  Future<void> saveStudyPlan(StudyPlanModel plan) =>
      throw UnsupportedError('Use submit to include the scheduling timezone.');

  @override
  Future<void> updateEventStatus(String eventId, ReviewSessionStatus status) =>
      throw UnsupportedError('Submit session progress instead.');

  @override
  Future<List<ReviewEventModel>> getReviewEvents({
    DateTime? start,
    DateTime? end,
  }) async {
    final response = await _request(() async {
      Future<Response<dynamic>> fetch() => _dio.get(
        '$_path/events',
        queryParameters: StudyReminders.supported
            ? {'notification_material': true}
            : null,
      );
      try {
        return await fetch();
      } on DioException catch (error) {
        final transient = const {DioExceptionType.connectionError, DioExceptionType.connectionTimeout, DioExceptionType.receiveTimeout}.contains(error.type) ||
            const {502, 503, 504}.contains(error.response?.statusCode);
        if (!transient) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 400));
        return fetch();
      }
    });
    return (response.data as List)
        .map(
          (row) => ReviewEventModel(
            id: row['id'] as String,
            sessionId: row['id'] as String,
            planId: row['plan_id'] as String,
            documentId: row['source_id'] as String,
            documentTitle: row['title'] as String,
            scheduledDateTime: DateTime.parse(row['at'] as String).toLocal(),
            reminderExpiresAt: DateTime.tryParse(
              row['expires_at'] as String? ?? '',
            ),
            reminderDeliveryDeadline: DateTime.tryParse(
              row['delivery_deadline'] as String? ?? '',
            ),
            mode: LearningMode.values.byName(row['mode'] as String),
            status: ReviewSessionStatus.values.byName(row['status'] as String),
            preview: row['preview'] as String,
            reminders: row['reminders'] as bool,
            planStatus: row['plan_status'] as String,
            notification: (row['notification'] as Map?)
                ?.cast<String, dynamic>(),
          ),
        )
        .where(
          (event) =>
              (start == null || !event.scheduledDateTime.isBefore(start)) &&
              (end == null || !event.scheduledDateTime.isAfter(end)),
        )
        .toList();
  }
}
