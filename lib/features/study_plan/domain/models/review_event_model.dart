import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import 'study_plan_model.dart';

enum ReviewSessionStatus {
  scheduled('Scheduled', Icons.schedule_rounded, AppColors.primary),
  completed('Completed', Icons.check_circle_rounded, AppColors.success),
  pending('Pending', Icons.hourglass_top_rounded, AppColors.warning),
  missed('Missed', Icons.cancel_outlined, AppColors.error),
  paused('Paused', Icons.pause_circle_outline, AppColors.warning),
  cancelled('Cancelled', Icons.cancel_outlined, AppColors.error),
  deferred('Deferred', Icons.schedule_rounded, AppColors.warning),
  suppressed('Suppressed', Icons.notifications_off_outlined, AppColors.warning),
  failed('Failed', Icons.error_outline, AppColors.error),
  delivered(
    'Delivered',
    Icons.notifications_active_outlined,
    AppColors.primary,
  );

  bool get countsTowardProgress => switch (this) {
    paused || cancelled || suppressed || failed => false,
    _ => true,
  };

  final String label;
  final IconData icon;
  final Color color;
  const ReviewSessionStatus(this.label, this.icon, this.color);
}

class ReviewEventModel {
  final String id;
  final String planId;
  final String documentId;
  final String documentTitle;
  final LearningMode mode;
  final DateTime scheduledDateTime;
  final DateTime? reminderExpiresAt;
  final DateTime? reminderDeliveryDeadline;
  final ReviewSessionStatus status;
  final String? sessionId;
  final int durationMinutes;
  final String preview;
  final bool reminders;
  final String planStatus;
  final Map<String, dynamic>? notification;
  final String contentState;
  final String? contentError;
  final int? contentErrorCode;
  final String? deliveryReason;
  final Map<String, dynamic>? quizPreview;
  final int quizQuestionCount;
  final int quizAnsweredCount;
  final int quizScore;
  final String learningPreview;
  final int assignedCount;
  final int reviewedCount;
  final DateTime? originalScheduledTime;
  bool get contentReady => contentState == 'ready';

  String get sessionKey => '$planId/${sessionId ?? id}';

  const ReviewEventModel({
    required this.id,
    required this.planId,
    required this.documentId,
    required this.documentTitle,
    required this.mode,
    required this.scheduledDateTime,
    this.reminderExpiresAt,
    this.reminderDeliveryDeadline,
    this.status = ReviewSessionStatus.scheduled,
    this.sessionId,
    this.durationMinutes = 15,
    this.preview = '',
    this.reminders = false,
    this.planStatus = 'active',
    this.notification,
    this.contentState = 'ready',
    this.contentError,
    this.contentErrorCode,
    this.deliveryReason,
    this.quizPreview,
    this.quizQuestionCount = 0,
    this.quizAnsweredCount = 0,
    this.quizScore = 0,
    this.learningPreview = '',
    this.assignedCount = 0,
    this.reviewedCount = 0,
    this.originalScheduledTime,
  });

  ReviewEventModel copyWith({
    String? id,
    String? planId,
    String? documentId,
    String? documentTitle,
    LearningMode? mode,
    DateTime? scheduledDateTime,
    ReviewSessionStatus? status,
    String? sessionId,
    int? durationMinutes,
  }) {
    return ReviewEventModel(
      id: id ?? this.id,
      planId: planId ?? this.planId,
      documentId: documentId ?? this.documentId,
      documentTitle: documentTitle ?? this.documentTitle,
      mode: mode ?? this.mode,
      scheduledDateTime: scheduledDateTime ?? this.scheduledDateTime,
      reminderExpiresAt: reminderExpiresAt,
      reminderDeliveryDeadline: reminderDeliveryDeadline,
      status: status ?? this.status,
      sessionId: sessionId ?? this.sessionId,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      preview: preview,
      reminders: reminders,
      planStatus: planStatus,
      notification: notification,
      contentState: contentState,
      contentError: contentError,
      contentErrorCode: contentErrorCode,
      deliveryReason: deliveryReason,
      quizPreview: quizPreview,
      quizQuestionCount: quizQuestionCount,
      quizAnsweredCount: quizAnsweredCount,
      quizScore: quizScore,
      learningPreview: learningPreview,
      assignedCount: assignedCount,
      reviewedCount: reviewedCount,
      originalScheduledTime: originalScheduledTime,
    );
  }
}

class StudyPlanSessionProgress {
  const StudyPlanSessionProgress({
    required this.completed,
    required this.total,
    this.questions = false,
  });

  factory StudyPlanSessionProgress.fromEvents(
    Iterable<ReviewEventModel> events, {
    bool countQuizQuestions = false,
  }) {
    final planned = events.where(
      (event) =>
          event.status != ReviewSessionStatus.cancelled &&
          event.planStatus != 'deleted',
    );
    final unique = <String, ReviewEventModel>{};
    for (final event in planned) {
      if (unique[event.sessionKey]?.status != ReviewSessionStatus.completed ||
          event.status == ReviewSessionStatus.completed) {
        unique[event.sessionKey] = event;
      }
    }
    final questions =
        countQuizQuestions &&
        unique.isNotEmpty &&
        unique.values.every((event) => event.mode == LearningMode.quiz);
    return StudyPlanSessionProgress(
      completed: unique.values.fold(
        0,
        (sum, event) =>
            sum +
            (questions
                ? event.status == ReviewSessionStatus.completed
                      ? event.quizQuestionCount.clamp(1, 50)
                      : event.quizAnsweredCount.clamp(
                          0,
                          event.quizQuestionCount,
                        )
                : event.status == ReviewSessionStatus.completed
                ? 1
                : 0),
      ),
      total: questions
          ? unique.values.fold(
              0,
              (sum, event) => sum + event.quizQuestionCount.clamp(1, 50),
            )
          : unique.length,
      questions: questions,
    );
  }

  final int completed;
  final int total;
  final bool questions;
  double get fraction => total == 0 ? 0 : completed / total;
}
