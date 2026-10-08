import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

enum TaskPriority {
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
  final String category;
  final TaskPriority priority;
  final DateTime dueDate;
  final bool isCompleted;
  final TimeOfDay? reminderTime;

  const TaskModel({
    required this.id,
    required this.title,
    this.description,
    this.category = 'General Study',
    this.priority = TaskPriority.medium,
    required this.dueDate,
    this.isCompleted = false,
    this.reminderTime,
  });

  TaskModel copyWith({
    String? id,
    String? title,
    String? description,
    String? category,
    TaskPriority? priority,
    DateTime? dueDate,
    bool? isCompleted,
    TimeOfDay? reminderTime,
  }) {
    return TaskModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      dueDate: dueDate ?? this.dueDate,
      isCompleted: isCompleted ?? this.isCompleted,
      reminderTime: reminderTime ?? this.reminderTime,
    );
  }

  bool get isOverdue {
    if (isCompleted) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return dueDay.isBefore(today);
  }
}
