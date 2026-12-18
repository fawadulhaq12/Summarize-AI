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
    );
  }
}
