import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

enum TaskPriority {
  none('None', AppColors.textTertiary),
  low('Low', AppColors.success),
  medium('Medium', AppColors.warning),
  high('High', AppColors.error);

  final String label;
  final Color color;
  const TaskPriority(this.label, this.color);
}

class TaskModel {
  final String id;
  final String title;
  final String? description;
  final String? assignedCategory;
  final TaskPriority priority;
  final DateTime? dueDate;
  final DateTime? dueAt;
  final DateTime? createdAt;
  final bool isCompleted;
  final DateTime? completedAt;
  final DateTime? reminderAt;

  const TaskModel({
    required this.id,
    required this.title,
    this.description,
    String? category,
    this.priority = TaskPriority.medium,
    this.dueDate,
    this.dueAt,
    this.createdAt,
    this.isCompleted = false,
    this.completedAt,
    this.reminderAt,
  }) : assignedCategory = category;

  String get category => assignedCategory ?? 'General Study';

  TaskModel withCompletion(bool completed, DateTime changedAt) => TaskModel(
    id: id,
    title: title,
    description: description,
    category: assignedCategory,
    priority: priority,
    dueDate: dueDate,
    dueAt: dueAt,
    createdAt: createdAt,
    isCompleted: completed,
    completedAt: completed ? changedAt : null,
    reminderAt: reminderAt,
  );

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    DateTime? timestamp(String key) => json[key] == null
        ? null
        : DateTime.parse(json[key] as String).toLocal();

    return TaskModel(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      category: json['category'] as String?,
      priority: TaskPriority.values.byName(json['priority'] as String),
      dueDate: timestamp('due_date'),
      dueAt: timestamp('due_at'),
      reminderAt: timestamp('reminder_at'),
      createdAt: timestamp('created_at'),
      isCompleted: json['is_completed'] as bool,
      completedAt: timestamp('completed_at'),
    );
  }

  Map<String, dynamic> toInput() => {
    'title': title.trim(),
    'description': description?.trim(),
    'category': assignedCategory?.trim(),
    'priority': priority.name,
    'due_date': dueDate?.toIso8601String().split('T').first,
    'due_at': dueAt?.toUtc().toIso8601String(),
    'reminder_at': reminderAt?.toUtc().toIso8601String(),
  };

  DateTime? get deadline {
    final day = dueDate;
    return dueAt ??
        (day == null ? null : DateTime(day.year, day.month, day.day + 1));
  }

  bool isOverdueAt(DateTime now) {
    final end = deadline;
    return !isCompleted &&
        end != null &&
        (dueAt == null ? !end.isAfter(now) : end.isBefore(now));
  }

  DateTime? get localDueDay =>
      dueAt == null ? dueDate : DateUtils.dateOnly(dueAt!.toLocal());

  bool isDueOn(DateTime day) => DateUtils.isSameDay(localDueDay, day);

  TimeOfDay? get reminderTime =>
      reminderAt == null ? null : TimeOfDay.fromDateTime(reminderAt!.toLocal());
}
