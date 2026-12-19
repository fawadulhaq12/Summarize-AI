import 'package:flutter/foundation.dart';

import '../services/study_schedule_rules.dart';
import 'study_plan_model.dart';

class StudyRecommendation {
  StudyRecommendation.fromJson(Map<String, dynamic> json)
    : sourceId = json['source_id'] as String,
      contentType = LearningMode.values.byName(json['content_type'] as String),
      wordCount = (json['analysis'] as Map)['word_count'] as int,
      topicCount = (json['analysis'] as Map)['topic_count'] as int?,
      complexity = (json['analysis'] as Map)['complexity'] as String?,
      explanation = json['explanation'] as String,
      assumptions = List<String>.from(json['assumptions'] as List),
      schedule = switch (json['recommendation']) {
        final Map config => RecommendedStudySchedule.fromJson(config),
        _ => null,
      };

  final String sourceId;
  final LearningMode contentType;
  final int wordCount;
  final int? topicCount;
  final String? complexity;
  final String explanation;
  final List<String> assumptions;
  final RecommendedStudySchedule? schedule;
}

class RecommendedStudySchedule {
  RecommendedStudySchedule.fromJson(Map config)
    : start = DateTime.parse(config['start_date'] as String),
      end = DateTime.parse(config['end_date'] as String),
      duration = config['duration_days'] as int,
      weekdays = Set<int>.from(config['weekdays'] as List),
      from = config['window_start'] as int,
      to = config['window_end'] as int,
      interval = config['interval'] as int,
      maximum = config['frequency'] as int,
      quantity = config['items_per_session'] as int,
      sessions = config['session_count'] as int,
      summaryLength = config['summary_length'] as String? ?? 'Short',
      timestamps = [
        for (final stamp in config['session_times'] as List)
          DateTime.parse(stamp as String).millisecondsSinceEpoch,
      ];

  final DateTime start;
  final DateTime end;
  final int duration;
  final Set<int> weekdays;
  final int from;
  final int to;
  final int interval;
  final int maximum;
  final int quantity;
  final int sessions;
  final String summaryLength;
  final List<int> timestamps;

  StudyPlanModel populate(StudyPlanModel draft) {
    final plan = draft.copyWith(
      startDate: start,
      endDate: end,
      date: start,
      weekdays: weekdays.intersection(StudyPlanModel.weekdaysInRange(start, end)),
      activeStartHour: from ~/ 60,
      activeStartMinute: from % 60,
      activeEndHour: to ~/ 60,
      activeEndMinute: to % 60,
      intervalMinutes: interval,
      maxNotifications: maximum,
      confirmedSlots: const [],
      summaryLength: draft.contentType == LearningMode.summary ? summaryLength : null,
      quizQuestionCount: draft.contentType == LearningMode.quiz
          ? quantity
          : null,
      flashcardCount: draft.contentType == LearningMode.flashcards
          ? quantity
          : null,
      keyPointCount: draft.contentType == LearningMode.keyPoints
          ? quantity
          : null,
    );
    return StudyScheduleRules.intervalOptions.contains(interval)
        ? plan
        : plan.copyWith(
            customIntervalUnit: StudyIntervalUnit.minutes,
            customIntervalInput: '$interval',
          );
  }

  bool matches(StudyPlanModel plan) =>
      plan.effectiveStartDate == start &&
      plan.effectiveEndDate == end &&
      setEquals(plan.weekdays, weekdays.intersection(StudyPlanModel.weekdaysInRange(start, end))) &&
      plan.activeStartHour * 60 + plan.activeStartMinute == from &&
      plan.activeEndHour * 60 + plan.activeEndMinute == to &&
      plan.intervalMinutes == interval &&
      plan.maxNotifications == maximum &&
      plan.itemsPerSession == quantity &&
      (plan.contentType != LearningMode.summary || plan.summaryLength == summaryLength);
}
