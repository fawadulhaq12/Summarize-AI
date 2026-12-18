import '../models/task_model.dart';

abstract class TasksRepository {
  Future<List<TaskModel>> getTasks();
  Future<TaskModel> addTask(TaskModel task);
  Future<TaskModel> updateTask(TaskModel task);
  Future<void> deleteTask(String taskId);
  Future<TaskModel> setTaskCompleted(String taskId, bool isCompleted);
}
