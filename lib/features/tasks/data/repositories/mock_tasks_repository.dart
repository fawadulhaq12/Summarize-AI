import 'package:flutter/material.dart';
import '../../domain/models/task_model.dart';
import '../../domain/repositories/tasks_repository.dart';

class MockTasksRepository implements TasksRepository {
  final List<TaskModel> _tasks = [];

  MockTasksRepository() {
    _initDefaultTasks();
  }

  void _initDefaultTasks() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _tasks.addAll([
      TaskModel(
        id: 't-1',
        title: 'Read Chapter 5 - Biological Neural Models',
        description:
            'Focus on synaptic weight plasticity and activation limits.',
        category: 'Biology Notes',
        priority: TaskPriority.medium,
        dueDate: today,
        isCompleted: false,
      ),
      TaskModel(
        id: 't-2',
        title: 'Complete 20 MCQs on Gradient Descent',
        description: 'Practice learning rate tuning and momentum questions.',
        category: 'AI & ML Practice',
        priority: TaskPriority.high,
        dueDate: today,
        reminderTime: const TimeOfDay(hour: 14, minute: 0),
        isCompleted: false,
      ),
      TaskModel(
        id: 't-3',
        title: 'Submit Project Synthesis Report',
        description: 'Review citations and executive summary section.',
        category: 'University Submission',
        priority: TaskPriority.high,
        dueDate: today.subtract(const Duration(days: 1)), // Overdue!
        isCompleted: false,
      ),
      TaskModel(
        id: 't-4',
        title: 'Review Summarized Key Concepts',
        description: 'Quick 10-minute recap of foundational definitions.',
        category: 'Study Session',
        priority: TaskPriority.low,
        dueDate: today,
        isCompleted: true,
      ),
    ]);
  }

  @override
  Future<List<TaskModel>> getTasks() async {
    await Future.delayed(const Duration(milliseconds: 100));
    return List.from(_tasks);
  }

  @override
  Future<void> addTask(TaskModel task) async {
    _tasks.insert(0, task);
  }

  @override
  Future<void> updateTask(TaskModel task) async {
    final idx = _tasks.indexWhere((t) => t.id == task.id);
    if (idx != -1) {
      _tasks[idx] = task;
    }
  }

  @override
  Future<void> deleteTask(String taskId) async {
    _tasks.removeWhere((t) => t.id == taskId);
  }

  @override
  Future<void> toggleTaskCompleted(String taskId) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx != -1) {
      _tasks[idx] = _tasks[idx].copyWith(isCompleted: !_tasks[idx].isCompleted);
    }
  }
}
