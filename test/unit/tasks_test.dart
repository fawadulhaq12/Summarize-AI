import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/features/tasks/data/repositories/api_tasks_repository.dart';
import 'package:summarizeai/features/tasks/domain/models/task_model.dart';
import 'package:summarizeai/features/tasks/domain/services/task_reminders.dart';
import 'package:summarizeai/features/tasks/presentation/providers/tasks_provider.dart';

void main() {
  final now = DateTime(2031, 8, 3, 11);
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = DateTime(now.year, now.month, now.day + 1);

  test('daily progress and overdue counts use independent calendar scopes', () {
    final completed = TaskModel(
      id: 'done',
      title: 'Done',
      dueDate: today,
      isCompleted: true,
    );
    final scheduled = TaskModel(
      id: 'timed',
      title: 'Timed',
      dueDate: today,
      dueAt: now,
    );
    final overdue = TaskModel(id: 'old', title: 'Overdue', dueDate: yesterday);
    final noDate = TaskModel(
      id: 'free',
      title: 'No date',
      priority: TaskPriority.high,
    );
    final dateOnly = TaskModel(id: 'day', title: 'Date only', dueDate: today);
    final state = TasksState(
      now: now,
      tasks: [completed, scheduled, overdue, noDate, dateOnly],
    );
    expect(state.completedCount, 1);
    expect(state.totalCount, 3);
    expect(state.progressRatio, closeTo(1 / 3, 0.001));
    expect(state.overdueTasks, [overdue]);
    expect(state.copyWith(activeFilter: 'Completed').filteredTasks, [
      completed,
    ]);
    expect(
      state.copyWith(activeFilter: 'Completed').progressRatio,
      state.progressRatio,
    );
    expect(state.copyWith(activeFilter: 'Pending').filteredTasks, [
      scheduled,
      overdue,
      noDate,
      dateOnly,
    ]);
    expect(
      scheduled.isOverdueAt(now.add(const Duration(milliseconds: 1))),
      isTrue,
    );
    expect(dateOnly.isOverdueAt(tomorrow), isTrue);
    expect(noDate.isOverdueAt(tomorrow), isFalse);
    final nextDay = state.copyWith(now: tomorrow);
    expect(nextDay.progressRatio, 0);
    expect(nextDay.totalCount, 0);
    expect(nextDay.overdueTasks, [scheduled, overdue, dateOnly]);
  });

  test(
    'Next Up considers due date, priority, scheduled time and creation order',
    () {
      TaskModel candidate(
        String id, {
        DateTime? date,
        TaskPriority priority = TaskPriority.medium,
        DateTime? reminder,
        DateTime? created,
        bool done = false,
      }) => TaskModel(
        id: id,
        title: id,
        dueDate: date,
        priority: priority,
        reminderAt: reminder,
        createdAt: created,
        isCompleted: done,
      );
      final old = candidate(
        'late',
        date: yesterday,
        priority: TaskPriority.low,
      );
      final later = candidate(
        'future',
        date: tomorrow,
        priority: TaskPriority.high,
      );
      final due = candidate('today', date: today, priority: TaskPriority.low);
      final high = candidate(
        'high',
        date: today,
        priority: TaskPriority.high,
        reminder: now,
      );
      final withEarlierTime = candidate(
        'early',
        date: today,
        priority: TaskPriority.high,
        reminder: now.subtract(const Duration(hours: 1)),
        created: now,
      );
      final oldest = candidate(
        'oldest',
        date: today,
        priority: TaskPriority.high,
        reminder: withEarlierTime.reminderAt,
        created: yesterday,
      );
      final undated = candidate('undated', priority: TaskPriority.high);
      final completed = candidate('completed', date: yesterday, done: true);
      var state = TasksState(
        now: now,
        tasks: [
          undated,
          later,
          high,
          old,
          due,
          withEarlierTime,
          oldest,
          completed,
        ],
      );
      for (final next in [
        old,
        oldest,
        withEarlierTime,
        high,
        due,
        later,
        undated,
      ]) {
        expect(state.nextUp, same(next));
        state = state.copyWith(
          tasks: state.tasks.where((task) => task != next).toList(),
        );
      }
      expect(state.nextUp, isNull);
    },
  );

  test(
    'API uses calendar dates, UTC timestamps and explicit writes scoped to the current owner',
    () async {
      final requests = <RequestOptions>[];
      final client = Dio(BaseOptions(baseUrl: 'https://task-test.invalid'));
      final repository = ApiTasksRepository(
        DioClient(dio: client),
        owner: 'account-a',
      );
      client.interceptors.add(
        InterceptorsWrapper(
          onRequest: (request, handler) {
            requests.add(request);
            final row = {
              'id': 'fixture',
              'title': 'Lecture',
              'description': null,
              'category': null,
              'priority': 'high',
              'due_date': '2031-08-03',
              'due_at': '2031-08-03T15:00:00Z',
              'reminder_at': '2031-08-03T14:00:00Z',
              'created_at': '2031-08-03T08:00:00Z',
              'is_completed': true,
              'completed_at': '2031-08-03T12:00:00Z',
            };
            handler.resolve(
              Response(
                requestOptions: request,
                data: request.method == 'GET' ? [row] : row,
              ),
            );
          },
        ),
      );
      final task = (await repository.getTasks()).single;
      expect(task.dueDate, today);
      expect(
        task.dueAt!.isAtSameMomentAs(DateTime.utc(2031, 8, 3, 15)),
        isTrue,
      );
      expect(task.completedAt, isNotNull);
      await repository.addTask(task);
      await repository.updateTask(task);
      await repository.setTaskCompleted(task.id, false);
      await repository.deleteTask(task.id);
      expect(requests.map((request) => request.method), [
        'GET',
        'POST',
        'PATCH',
        'PATCH',
        'DELETE',
      ]);
      expect(
        requests.every(
          (request) => request.headers['X-Task-Owner'] == 'account-a',
        ),
        isTrue,
      );
      expect(requests[1].data['due_date'], '2031-08-03');
      expect(requests[1].data['reminder_at'], '2031-08-03T14:00:00.000Z');
      expect(requests[2].data.containsKey('is_completed'), isFalse);
      expect(requests[3].data, {'is_completed': false});
    },
  );

  test('task reads recover from one transient service error', () async {
    var calls = 0;
    final dio = Dio(BaseOptions(baseUrl: 'https://task-test.invalid'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          calls++;
          if (calls == 1) {
            handler.reject(
              DioException(
                requestOptions: request,
                type: DioExceptionType.badResponse,
                response: Response(requestOptions: request, statusCode: 503),
              ),
              true,
            );
          } else {
            handler.resolve(
              Response(requestOptions: request, data: <dynamic>[]),
            );
          }
        },
      ),
    );
    final repository = ApiTasksRepository(DioClient(dio: dio), owner: 'owner');
    expect(await repository.getTasks(), isEmpty);
    expect(calls, 2);
  });

  testWidgets(
    'task channel writes owner-scoped reminders and drops completed tasks',
    (tester) async {
      final calls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(TaskReminders.channel, (call) async {
        calls.add(call);
        return call.method == 'permission' ? true : null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(TaskReminders.channel, null),
      );
      final reminder = TaskModel(
        id: 'new',
        title: 'Assigned reading',
        reminderAt: tomorrow,
      );
      final done = TaskModel(
        id: 'done',
        title: 'Reviewed',
        reminderAt: tomorrow,
        isCompleted: true,
      );
      await TaskReminders.reconcile('owner', [
        reminder,
        done,
        const TaskModel(id: 'none', title: 'No reminder'),
      ]);
      await TaskReminders.reconcile('owner', []);
      await TaskReminders.reconcile(null, []);
      expect(calls.first.arguments, {
        'owner': 'owner',
        'tasks': [
          {
            'id': 'new',
            'title': 'Assigned reading',
            'at': tomorrow.millisecondsSinceEpoch,
          },
        ],
      });
      expect(calls[1].arguments, {'owner': 'owner', 'tasks': []});
      expect(calls[2].arguments, {'owner': null, 'tasks': []});
    },
  );
}
