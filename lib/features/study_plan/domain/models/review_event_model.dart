import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import 'study_plan_model.dart';

enum ReviewSessionStatus {
  scheduled('Scheduled', Icons.schedule_rounded, AppColors.primary),
  completed('Completed', Icons.check_circle_rounded, AppColors.success),
  pending('Pending', Icons.hourglass_top_rounded, AppColors.warning),
  missed('Missed', Icons.cancel_outlined, AppColors.error);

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
  final ReviewSessionStatus status;
  final String? sessionId;
  final int durationMinutes;

  const ReviewEventModel({
    required this.id,
    required this.planId,
    required this.documentId,
    required this.documentTitle,
    required this.mode,
    required this.scheduledDateTime,
    this.status = ReviewSessionStatus.scheduled,
    this.sessionId,
    this.durationMinutes = 15,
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
      status: status ?? this.status,
      sessionId: sessionId ?? this.sessionId,
      durationMinutes: durationMinutes ?? this.durationMinutes,
    );
  }
}
