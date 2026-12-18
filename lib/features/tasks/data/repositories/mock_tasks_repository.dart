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
        reminderAt: DateTime(today.year, today.month, today.day, 14),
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
  Future<TaskModel> addTask(TaskModel task) async {
    final existing = _tasks.where((item) => item.id == task.id).firstOrNull;
    if (existing != null) return existing;
    _tasks.insert(0, task);
    return task;
  }

  @override
  Future<TaskModel> updateTask(TaskModel task) async {
    final idx = _tasks.indexWhere((t) => t.id == task.id);
    if (idx == -1) throw StateError('Task not found');
    _tasks[idx] = task;
    return task;
  }

  @override
  Future<void> deleteTask(String taskId) async {
    _tasks.removeWhere((t) => t.id == taskId);
  }

  @override
  Future<TaskModel> setTaskCompleted(String taskId, bool isCompleted) async {
    final idx = _tasks.indexWhere((t) => t.id == taskId);
    if (idx == -1) throw StateError('Task not found');
    final previous = _tasks[idx];
    if (previous.isCompleted == isCompleted) return previous;
    return _tasks[idx] = TaskModel(
      id: previous.id,
      title: previous.title,
      description: previous.description,
      category: previous.assignedCategory,
      priority: previous.priority,
      dueDate: previous.dueDate,
      dueAt: previous.dueAt,
      reminderAt: previous.reminderAt,
      createdAt: previous.createdAt,
      isCompleted: isCompleted,
      completedAt: isCompleted ? DateTime.now() : null,
    );
  }
}
