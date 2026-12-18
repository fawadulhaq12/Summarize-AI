import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/request_failure_message.dart';
import '../../domain/models/task_model.dart';
import '../../domain/repositories/tasks_repository.dart';

class TaskRequestException implements Exception {
  const TaskRequestException(this.message);
  final String message;
}

class ApiTasksRepository implements TasksRepository {
  const ApiTasksRepository(this.client, {this.owner});
  final DioClient client;
  final String? owner;
  static const _path = '/tasks';
  Options get _options =>
      Options(headers: {if (owner != null) 'X-Task-Owner': owner});

  Future<T> _request<T>(Future<T> Function() send) async {
    try {
      return await send();
    } on DioException catch (error) {
      final data = error.response?.data;
      final detail = data is Map ? data['detail'] : null;
      throw TaskRequestException(switch (error.response?.statusCode) {
        401
            when detail ==
                'Your account changed. Reopen Daily Tasks and try again.' =>
          'Your account changed. Reopen Daily Tasks and try again.',
        401 => 'Your session expired. Sign in again.',
        404 =>
          'This task could not be found. Refresh your tasks and try again.',
        409 || 422 =>
          detail is String ? detail : 'Check the task details and try again.',
        503 when detail == 'Task storage is unavailable. Please try again.' =>
          'Daily Tasks couldn’t access saved tasks. Please try again.',
        _ => requestFailureMessage(error, 'Daily Tasks'),
      });
    } on FormatException {
      throw const TaskRequestException(
        'The task service sent an unexpected response. Please try again.',
      );
    } on TypeError {
      throw const TaskRequestException(
        'The task service sent an unexpected response. Please try again.',
      );
    } on ArgumentError {
      throw const TaskRequestException(
        'The task service sent an unexpected response. Please try again.',
      );
    }
  }

  @override
  Future<List<TaskModel>> getTasks() => _request(() async {
    Future<Response<List<dynamic>>> fetch() =>
        client.dio.get<List<dynamic>>(_path, options: _options);
    Response<List<dynamic>> response;
    try {
      response = await fetch();
    } on DioException catch (error) {
      final transient =
          const {
            DioExceptionType.connectionError,
            DioExceptionType.connectionTimeout,
            DioExceptionType.receiveTimeout,
          }.contains(error.type) ||
          const {502, 503, 504}.contains(error.response?.statusCode);
      if (!transient) rethrow;
      // Only retry the read, once. Mutations retain their existing idempotency and explicit retry flow.
      await Future<void>.delayed(const Duration(milliseconds: 400));
      response = await fetch();
    }
    return [
      for (final row in response.data!)
        TaskModel.fromJson(row as Map<String, dynamic>),
    ];
  });

  @override
  Future<TaskModel> addTask(TaskModel task) => _request(() async {
    final response = await client.dio.post<Map<String, dynamic>>(
      _path,
      data: {'id': task.id, ...task.toInput()},
      options: _options,
    );
    return TaskModel.fromJson(response.data!);
  });

  @override
  Future<TaskModel> updateTask(TaskModel task) => _request(() async {
    final response = await client.dio.patch<Map<String, dynamic>>(
      '$_path/${task.id}',
      data: task.toInput(),
      options: _options,
    );
    return TaskModel.fromJson(response.data!);
  });

  @override
  Future<TaskModel> setTaskCompleted(String taskId, bool isCompleted) =>
      _request(() async {
        final response = await client.dio.patch<Map<String, dynamic>>(
          '$_path/$taskId/completion',
          data: {'is_completed': isCompleted},
          options: _options,
        );
        return TaskModel.fromJson(response.data!);
      });

  @override
  Future<void> deleteTask(String taskId) => _request(() async {
    await client.dio.delete<void>('$_path/$taskId', options: _options);
  });
}
