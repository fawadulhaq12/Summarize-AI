import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

enum ActionItemStatus {
  proposed('Proposed', AppColors.warning),
  approved('Approved', AppColors.info),
  converted('Converted to Task', AppColors.success),
  dismissed('Dismissed', AppColors.textTertiary);

  final String label;
  final Color color;
  const ActionItemStatus(this.label, this.color);
}

enum ActionItemPriority {
  low('Low', AppColors.success),
  medium('Medium', AppColors.warning),
  high('High', AppColors.error);

  final String label;
  final Color color;
  const ActionItemPriority(this.label, this.color);
}

class ActionItemSourceReference {
  final String section;
  final String excerpt;
  final int? pageNumber;

  const ActionItemSourceReference({
    required this.section,
    required this.excerpt,
    this.pageNumber,
  });

  String get label {
    if (pageNumber != null) {
      return '$section (Page $pageNumber)';
    }
    return section;
  }
}

class ActionItem {
  final String id;
  final String summaryId;
  final String title;
  final String? description;
  final ActionItemPriority priority;
  final DateTime?
  deadline; // Null by default; never invent deadlines without source basis
  final ActionItemStatus status;
  final bool isSelected;
  final ActionItemSourceReference? sourceReference;

  const ActionItem({
    required this.id,
    required this.summaryId,
    required this.title,
    this.description,
    this.priority = ActionItemPriority.medium,
    this.deadline,
    this.status = ActionItemStatus.proposed,
    this.isSelected = true,
    this.sourceReference,
  });

  bool get isApproved => status == ActionItemStatus.approved;
  bool get isConverted => status == ActionItemStatus.converted;
  bool get isDismissed => status == ActionItemStatus.dismissed;

  ActionItem copyWith({
    String? id,
    String? summaryId,
    String? title,
    String? description,
    ActionItemPriority? priority,
    DateTime? deadline,
    bool clearDeadline = false,
    ActionItemStatus? status,
    bool? isSelected,
    ActionItemSourceReference? sourceReference,
  }) {
    return ActionItem(
      id: id ?? this.id,
      summaryId: summaryId ?? this.summaryId,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      deadline: clearDeadline ? null : (deadline ?? this.deadline),
      status: status ?? this.status,
      isSelected: isSelected ?? this.isSelected,
      sourceReference: sourceReference ?? this.sourceReference,
    );
  }
}
