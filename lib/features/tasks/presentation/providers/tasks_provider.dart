import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/providers/core_providers.dart';
import '../../../../core/utils/record_id.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/api_tasks_repository.dart';
import '../../domain/models/task_model.dart';
import '../../domain/repositories/tasks_repository.dart';

final taskClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final tasksOwnerProvider = Provider<String?>(
  (ref) =>
      ref.watch(authNotifierProvider.select((auth) => auth.valueOrNull?.id)),
);

final tasksRepositoryProvider = Provider<TasksRepository>(
  (ref) => ApiTasksRepository(
    ref.watch(dioClientProvider),
    owner: ref.watch(tasksOwnerProvider),
  ),
);

String newTaskId() => newRecordId();

class TasksState {
  const TasksState({
    required this.now,
    this.tasks = const [],
    this.activeFilter = 'All',
    this.isLoading = false,
    this.hasLoaded = false,
    this.error,
    this.busy = const {},
  });

  final DateTime now;
  final List<TaskModel> tasks;
  final String activeFilter;
  final bool isLoading;
  final bool hasLoaded;
  final String? error;
  final Set<String> busy;

  TasksState copyWith({
    DateTime? now,
    List<TaskModel>? tasks,
    String? activeFilter,
    bool? isLoading,
    bool? hasLoaded,
    String? error,
    bool clearError = false,
    Set<String>? busy,
  }) => TasksState(
    now: now ?? this.now,
    tasks: tasks ?? this.tasks,
    activeFilter: activeFilter ?? this.activeFilter,
    isLoading: isLoading ?? this.isLoading,
    hasLoaded: hasLoaded ?? this.hasLoaded,
    error: clearError ? null : error ?? this.error,
    busy: busy ?? this.busy,
  );

  List<TaskModel> get filteredTasks => switch (activeFilter) {
    'Pending' => tasks.where((task) => !task.isCompleted).toList(),
    'Completed' => tasks.where((task) => task.isCompleted).toList(),
    _ => tasks,
  };

  List<TaskModel> get overdueTasks =>
      tasks.where((task) => task.isOverdueAt(now)).toList();
  List<TaskModel> get dailyTasks =>
      tasks.where((task) => task.isDueOn(now)).toList();
  int get totalCount => dailyTasks.length;
  int get completedCount => dailyTasks.where((task) => task.isCompleted).length;
  double get progressRatio => totalCount == 0 ? 0 : completedCount / totalCount;

  List<TaskModel> get pendingToday =>
      _orderedPending(dailyTasks.where((task) => !task.isCompleted));

  TaskModel? get nextUp =>
      _orderedPending(tasks.where((task) => !task.isCompleted)).firstOrNull;

  List<TaskModel> _orderedPending(Iterable<TaskModel> candidates) {
    return candidates.toList()..sort((left, right) {
      final overdue = (right.isOverdueAt(now) ? 1 : 0).compareTo(
        left.isOverdueAt(now) ? 1 : 0,
      );
      if (overdue != 0) return overdue;
      final deadline = _compareDates(left.deadline, right.deadline);
      if (deadline != 0) return deadline;
      final priority = right.priority.index.compareTo(left.priority.index);
      if (priority != 0) return priority;
      final scheduled = _compareDates(left.reminderAt, right.reminderAt);
      if (scheduled != 0) return scheduled;
      final created = _compareDates(left.createdAt, right.createdAt);
      return created != 0 ? created : left.id.compareTo(right.id);
    });
  }

  static int _compareDates(DateTime? left, DateTime? right) {
    if (left == null) return right == null ? 0 : 1;
    return right == null ? -1 : left.compareTo(right);
  }
}

class TasksNotifier extends StateNotifier<TasksState> {
  TasksNotifier(this._repository, this.now, {required bool signedIn})
    : _signedIn = signedIn,
      super(TasksState(now: now(), isLoading: signedIn)) {
    if (signedIn) unawaited(loadTasks());
  }

  final TasksRepository _repository;
  final DateTime Function() now;
  final bool _signedIn;
  Timer? _clockTimer;
  Future<void>? _loadRequest;

  Future<void> loadTasks() {
    if (!mounted || !_signedIn || state.busy.isNotEmpty) return Future.value();
    return _loadRequest ??= _fetchTasks().whenComplete(() {
      _loadRequest = null;
    });
  }

  Future<void> _fetchTasks() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final tasks = await _repository.getTasks();
      if (!mounted) return;
      state = state.copyWith(
        tasks: List.unmodifiable(tasks),
        now: now(),
        hasLoaded: true,
      );
    } catch (error) {
      if (mounted) state = state.copyWith(error: taskErrorMessage(error));
    } finally {
      if (mounted) {
        state = state.copyWith(isLoading: false);
        _watchClock();
      }
    }
  }

  void refreshClock() {
    if (!mounted) return;
    final current = now();
    if (!DateUtils.isSameDay(current, state.now) ||
        current.timeZoneOffset != state.now.timeZoneOffset ||
        state.tasks.any(
          (task) => task.isOverdueAt(current) != task.isOverdueAt(state.now),
        )) {
      state = state.copyWith(now: current);
    }
    _watchClock();
  }

  void _watchClock() {
    _clockTimer?.cancel();
    final current = now();
    final tomorrow = DateTime(current.year, current.month, current.day + 1);
    // Also poll for manual clock or timezone changes while the app remains open.
    var nextRefresh = current.add(const Duration(seconds: 30));
    if (tomorrow.isBefore(nextRefresh)) nextRefresh = tomorrow;
    for (final task in state.tasks) {
      final deadline = task.deadline;
      if (deadline == null || task.isCompleted) continue;
      final expires = task.dueAt == null
          ? deadline
          : deadline.add(const Duration(milliseconds: 1));
      if (expires.isAfter(current) && expires.isBefore(nextRefresh)) {
        nextRefresh = expires;
      }
    }
    _clockTimer = Timer(nextRefresh.difference(current), refreshClock);
  }

  void setFilter(String filter) {
    if (!mounted || filter == state.activeFilter) return;
    state = state.copyWith(activeFilter: filter);
  }

  // Daily Study Goals and Action Items also create tasks through this provider.
  Future<void> createTask({
    required String title,
    String? description,
    required String category,
    required TaskPriority priority,
    required DateTime dueDate,
    TimeOfDay? reminderTime,
  }) async {
    if (mounted && _signedIn && !state.hasLoaded) await loadTasks();
    final saved = await saveTask(
      TaskModel(
        id: newTaskId(),
        title: title,
        description: description,
        category: category,
        priority: priority,
        dueDate: DateUtils.dateOnly(dueDate),
        reminderAt: reminderTime == null
            ? null
            : DateTime(
                dueDate.year,
                dueDate.month,
                dueDate.day,
                reminderTime.hour,
                reminderTime.minute,
              ),
      ),
      editing: false,
    );
    if (saved == null) {
      throw const TaskRequestException(
        'Couldn’t save the task. Refresh your tasks and try again.',
      );
    }
  }

  Future<void> toggleTaskCompleted(String id) async {
    if (!mounted) return;
    final task = state.tasks.where((item) => item.id == id).firstOrNull;
    if (task != null) await setTaskCompleted(id, !task.isCompleted);
  }

  Future<TaskModel?> saveTask(TaskModel task, {required bool editing}) async {
    TaskModel? record;
    final committed = await _mutate(task.id, () async {
      final saved = editing
          ? await _repository.updateTask(task)
          : await _repository.addTask(task);
      if (!mounted) return;
      record = saved;
      final tasks = state.tasks.where((item) => item.id != saved.id).toList();
      final previous = state.tasks.indexWhere((item) => item.id == saved.id);
      tasks.insert(previous < 0 ? 0 : previous, saved);
      state = state.copyWith(tasks: List.unmodifiable(tasks), now: now());
    });
    return committed ? record : null;
  }

  Future<bool> deleteTask(String id) => _mutate(id, () async {
    await _repository.deleteTask(id);
    if (!mounted) return;
    state = state.copyWith(
      tasks: List.unmodifiable(state.tasks.where((task) => task.id != id)),
      now: now(),
    );
  });

  Future<bool> setTaskCompleted(String id, bool completed) async {
    if (!mounted) return false;
    final previous = state.tasks.where((task) => task.id == id).firstOrNull;
    if (previous == null || previous.isCompleted == completed) return false;
    return _mutate(id, () async {
      _replaceTask(previous.withCompletion(completed, now()));
      try {
        final saved = await _repository.setTaskCompleted(id, completed);
        if (mounted) _replaceTask(saved);
      } catch (_) {
        if (mounted) _replaceTask(previous);
        rethrow;
      }
    });
  }

  void _replaceTask(TaskModel record) {
    state = state.copyWith(
      tasks: List.unmodifiable(
        state.tasks.map((task) => task.id == record.id ? record : task),
      ),
      now: now(),
    );
  }

  Future<bool> _mutate(String id, Future<void> Function() operation) async {
    if (!mounted ||
        _loadRequest != null ||
        state.busy.contains(id) ||
        !state.hasLoaded) {
      return false;
    }
    state = state.copyWith(busy: {...state.busy, id});
    try {
      await operation();
      return mounted;
    } finally {
      if (mounted) {
        state = state.copyWith(busy: {...state.busy}..remove(id));
        _watchClock();
      }
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }
}

String taskErrorMessage(Object error) => error is TaskRequestException
    ? error.message
    : 'Something went wrong while saving or loading tasks. Please try again.';

final tasksNotifierProvider = StateNotifierProvider<TasksNotifier, TasksState>((
  ref,
) {
  final owner = ref.watch(tasksOwnerProvider);
  return TasksNotifier(
    ref.watch(tasksRepositoryProvider),
    ref.watch(taskClockProvider),
    signedIn: owner != null,
  );
});
