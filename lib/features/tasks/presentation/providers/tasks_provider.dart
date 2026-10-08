import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/mock_tasks_repository.dart';
import '../../domain/models/task_model.dart';
import '../../domain/repositories/tasks_repository.dart';

final tasksRepositoryProvider = Provider<TasksRepository>((ref) {
  return MockTasksRepository();
});

class TasksState {
  final List<TaskModel> tasks;
  final String activeFilter; // 'All', 'Pending', 'Completed'
  final bool isLoading;

  const TasksState({
    this.tasks = const [],
    this.activeFilter = 'All',
    this.isLoading = false,
  });

  TasksState copyWith({
    List<TaskModel>? tasks,
    String? activeFilter,
    bool? isLoading,
  }) {
    return TasksState(
      tasks: tasks ?? this.tasks,
      activeFilter: activeFilter ?? this.activeFilter,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  List<TaskModel> get filteredTasks {
    return tasks.where((t) {
      if (activeFilter == 'Pending') return !t.isCompleted;
      if (activeFilter == 'Completed') return t.isCompleted;
      return true;
    }).toList();
  }

  List<TaskModel> get overdueTasks => tasks.where((t) => t.isOverdue).toList();

  int get totalCount => tasks.length;
  int get completedCount => tasks.where((t) => t.isCompleted).length;
  int get pendingCount => tasks.where((t) => !t.isCompleted).length;

  double get progressRatio =>
      totalCount > 0 ? (completedCount / totalCount) : 0.0;
}

class TasksNotifier extends StateNotifier<TasksState> {
  final Ref _ref;

  TasksNotifier(this._ref) : super(const TasksState(isLoading: true)) {
    loadTasks();
  }

  Future<void> loadTasks() async {
    state = state.copyWith(isLoading: true);
    final repo = _ref.read(tasksRepositoryProvider);
    final list = await repo.getTasks();
    state = state.copyWith(tasks: list, isLoading: false);
  }

  void setFilter(String filter) {
    state = state.copyWith(activeFilter: filter);
  }

  Future<void> createTask({
    required String title,
    String? description,
    required String category,
    required TaskPriority priority,
    required DateTime dueDate,
    TimeOfDay? reminderTime,
  }) async {
    final newTask = TaskModel(
      id: 'task-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      description: description,
      category: category,
      priority: priority,
      dueDate: dueDate,
      reminderTime: reminderTime,
    );

    final repo = _ref.read(tasksRepositoryProvider);
    await repo.addTask(newTask);
    final updated = List<TaskModel>.from(state.tasks)..insert(0, newTask);
    state = state.copyWith(tasks: updated);
  }

  Future<void> editTask(TaskModel task) async {
    final repo = _ref.read(tasksRepositoryProvider);
    await repo.updateTask(task);
    final updated = state.tasks.map((t) => t.id == task.id ? task : t).toList();
    state = state.copyWith(tasks: updated);
  }

  Future<void> deleteTask(String taskId) async {
    final repo = _ref.read(tasksRepositoryProvider);
    await repo.deleteTask(taskId);
    final updated = state.tasks.where((t) => t.id != taskId).toList();
    state = state.copyWith(tasks: updated);
  }

  Future<void> toggleTaskCompleted(String taskId) async {
    final repo = _ref.read(tasksRepositoryProvider);
    await repo.toggleTaskCompleted(taskId);
    final updated = state.tasks.map((t) {
      if (t.id == taskId) {
        return t.copyWith(isCompleted: !t.isCompleted);
      }
      return t;
    }).toList();
    state = state.copyWith(tasks: updated);
  }
}

final tasksNotifierProvider = StateNotifierProvider<TasksNotifier, TasksState>((
  ref,
) {
  return TasksNotifier(ref);
});
