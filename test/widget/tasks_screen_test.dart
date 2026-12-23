import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/widgets/app_button.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/navigation/presentation/screens/main_shell.dart';
import 'package:summarizeai/features/settings/presentation/providers/settings_provider.dart';
import 'package:summarizeai/features/tasks/data/repositories/api_tasks_repository.dart';
import 'package:summarizeai/features/tasks/domain/models/task_model.dart';
import 'package:summarizeai/features/tasks/domain/services/task_reminders.dart';
import 'package:summarizeai/features/tasks/domain/repositories/tasks_repository.dart';
import 'package:summarizeai/features/tasks/presentation/providers/tasks_provider.dart';
import 'package:summarizeai/features/tasks/presentation/screens/tasks_screen.dart';

class _TasksStore implements TasksRepository {
  _TasksStore([List<TaskModel> seed = const []]) {
    for (final task in seed) {
      rows[task.id] = task;
    }
  }

  final rows = <String, TaskModel>{};
  int loads = 0;
  int saves = 0;
  bool unavailable = false;
  bool failMutation = false;
  Completer<void>? saving;
  Completer<void>? loading;
  Completer<void>? completing;
  final saveIds = <String>[];
  static const offline = TaskRequestException(
    'Task storage is unavailable. Please try again.',
  );

  @override
  Future<List<TaskModel>> getTasks() async {
    loads++;
    await loading?.future;
    if (unavailable) throw offline;
    return rows.values.toList();
  }

  @override
  Future<TaskModel> addTask(TaskModel task) async {
    saves++;
    saveIds.add(task.id);
    await saving?.future;
    if (failMutation) throw offline;
    return rows.putIfAbsent(task.id, () => task);
  }

  @override
  Future<TaskModel> updateTask(TaskModel task) async {
    if (failMutation) throw offline;
    expect(rows.containsKey(task.id), isTrue);
    final previous = rows[task.id]!;
    return rows[task.id] = TaskModel(
      id: task.id,
      title: task.title,
      category: task.assignedCategory,
      description: task.description,
      priority: task.priority,
      dueDate: task.dueDate,
      dueAt: task.dueAt,
      reminderAt: task.reminderAt,
      isCompleted: previous.isCompleted,
      completedAt: previous.completedAt,
    );
  }

  @override
  Future<void> deleteTask(String taskId) async {
    if (failMutation) throw offline;
    rows.remove(taskId);
  }

  @override
  Future<TaskModel> setTaskCompleted(String taskId, bool isCompleted) async {
    if (completing case final gate?) await gate.future;
    if (failMutation) throw offline;
    final task = rows[taskId]!;
    return rows[taskId] = TaskModel(
      id: task.id,
      title: task.title,
      category: task.assignedCategory,
      description: task.description,
      priority: task.priority,
      dueDate: task.dueDate,
      dueAt: task.dueAt,
      reminderAt: task.reminderAt,
      isCompleted: isCompleted,
      completedAt: isCompleted ? DateTime.now() : null,
    );
  }
}

final _testDay = DateTime(2031, 8, 3, 9, 30);

Future<void> _pump(
  WidgetTester tester,
  _TasksStore store, {
  DateTime Function()? clock,
  ThemeMode theme = ThemeMode.light,
  double scale = 1,
  GoRouter? router,
  String? initialTaskId,
  bool notifications = false,
}) async {
  SharedPreferences.setMockInitialValues({
    kNotificationPreferenceKey: notifications,
  });
  final storage = StorageService(await SharedPreferences.getInstance());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tasksRepositoryProvider.overrideWithValue(store),
        tasksOwnerProvider.overrideWithValue('fixture-account'),
        taskClockProvider.overrideWithValue(clock ?? () => _testDay),
        notificationPreferenceProvider.overrideWith(
          (_) => NotificationPreferenceNotifier(storage),
        ),
      ],
      child: router != null
          ? MaterialApp.router(routerConfig: router)
          : MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: TasksScreen(initialTaskId: initialTaskId),
            ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  final button = find.descendant(
    of: finder,
    matching: find.byType(ElevatedButton),
  );
  await tester.tap(button.evaluate().length == 1 ? button : finder);
  await tester.pumpAndSettle();
}

Future<void> _setWheel(WidgetTester tester, String label, int index) async {
  final wheel = tester.widget<CupertinoPicker>(find.byKey(ValueKey(label)));
  wheel.scrollController!.jumpToItem(index);
  await tester.pumpAndSettle();
}

Finder _field(int index) => find.byType(TextFormField).at(index);
Finder _button(String label) => find.widgetWithText(AppButton, label);
Finder _sheetOption(String label) => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.widgetWithText(ListTile, label),
);
Finder _task(String id) => find.byKey(ValueKey(id));
Finder _check(String id) =>
    find.descendant(of: _task(id), matching: find.byType(Checkbox));
Finder _openRow(String id) =>
    find.descendant(of: _task(id), matching: find.byType(InkWell)).first;

Future<void> _openTaskAction(
  WidgetTester tester,
  String id,
  String action,
) async {
  await _tap(tester, _openRow(id));
  if (action == 'Edit Task') {
    await _tap(tester, find.text('Edit Task'));
  } else {
    await _tap(tester, find.byTooltip('Task options'));
    await _tap(tester, find.text(action));
  }
}

void main() {
  testWidgets(
    'Tasks retains loaded data on failed resume and recovers on next resume',
    (tester) async {
      final store = _TasksStore([
        TaskModel(id: 'resume', title: 'Read saved notes', dueDate: _testDay),
      ]);
      await _pump(tester, store);
      expect(find.text('Read saved notes'), findsOneWidget);
      store.unavailable = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Read saved notes'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      store.unavailable = false;
      store.rows['resume'] = TaskModel(
        id: 'resume',
        title: 'Updated notes',
        dueDate: _testDay,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Updated notes'), findsOneWidget);
      expect(store.loads, 3);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'sheets retain confirmed values across dismissal and handle leap day and midnight',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 650);
      addTearDown(tester.view.reset);
      final store = _TasksStore();
      await _pump(
        tester,
        store,
        clock: () => DateTime(2032, 2, 28, 20),
        scale: 1.2,
      );
      await _tap(tester, _button('Add Task'));
      await tester.enterText(_field(0), 'Leap day revision');
      await tester.enterText(_field(1), 'Keep these notes');
      await _tap(tester, find.text('Date'));
      await _tap(tester, find.byTooltip('Next week'));
      expect(find.text('March 2032'), findsOneWidget);
      await _tap(tester, find.byTooltip('Previous week'));
      final dates = MaterialLocalizations.of(
        tester.element(find.text('Date & time')),
      );
      await _tap(
        tester,
        find.bySemanticsLabel(dates.formatFullDate(DateTime(2032, 2, 29))),
      );
      await _setWheel(tester, 'Hours', 11);
      await _setWheel(tester, 'AM or PM', 0);
      await _tap(tester, _button('Set date & time'));

      await _tap(tester, find.text('Time'));
      await _setWheel(tester, 'AM or PM', 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Priority'));
      expect(tester.widget<ListTile>(_sheetOption('Medium')).selected, isTrue);
      await _tap(tester, _sheetOption('High'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Priority'));
      expect(tester.widget<ListTile>(_sheetOption('Medium')).selected, isTrue);
      await _tap(tester, _sheetOption('Low'));
      await _tap(tester, _button('Set priority'));
      await _tap(tester, find.text('Reminder'));
      await _tap(tester, _sheetOption('30 minutes before'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Reminder'));
      expect(tester.widget<ListTile>(_sheetOption('None')).selected, isTrue);
      await _tap(tester, _sheetOption('At task time'));
      await _tap(tester, _button('Set reminder'));
      expect(store.saves, 0);
      await _tap(tester, _button('Save Task'));
      final saved = store.rows.values.single;
      expect(saved.description, 'Keep these notes');
      expect(saved.dueAt?.toLocal(), DateTime(2032, 2, 29));
      expect(saved.reminderAt, saved.dueAt);
      expect(saved.priority, TaskPriority.low);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await _tap(
        tester,
        find.bySemanticsLabel(dates.formatFullDate(DateTime(2032, 2, 29))),
      );
      await _openTaskAction(tester, saved.id, 'Edit Task');
      await _tap(tester, find.text('Time'));
      await _setWheel(tester, 'AM or PM', 1);
      await _tap(tester, _button('Set date & time'));
      await _tap(tester, _button('Save Changes'));
      final updated = store.rows.values.single;
      expect(updated.id, saved.id);
      expect(updated.dueAt?.toLocal(), DateTime(2032, 2, 29, 12));
      expect(updated.reminderAt, updated.dueAt);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Completed tab keeps progress scoped to the day and reopens by ID',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final due = _testDay.add(const Duration(hours: 3));
      final store = _TasksStore([
        TaskModel(
          id: 'complete',
          title: 'Completed task with a long title that needs to wrap',
          dueAt: due,
          isCompleted: true,
          completedAt: _testDay,
        ),
        TaskModel(id: 'pending', title: 'Pending task', dueDate: _testDay),
      ]);
      await _pump(tester, store);
      await _tap(tester, find.text('Completed').first);
      expect(find.text('1 of 2 completed'), findsOneWidget);
      expect(_task('pending'), findsNothing);
      expect(_button('Add Task'), findsNothing);
      final row = _task('complete');
      final time = TimeOfDay.fromDateTime(due).format(tester.element(row));
      final scheduledTime = find.descendant(of: row, matching: find.text(time));
      expect(tester.getCenter(scheduledTime).dx, greaterThan(230));

      await _tap(tester, find.byTooltip('Open calendar'));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, _check('complete'));
      expect(find.text('0 of 2 completed'), findsOneWidget);
      expect(find.text('No completed tasks yet.'), findsOneWidget);
      expect(store.rows['complete']!.completedAt, isNull);
      await _tap(tester, find.text('Pending').first);
      expect(row, findsOneWidget);
      expect(store.loads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'populated day sorts times and keeps each queued Undo bound to its task',
    (tester) async {
      final store = _TasksStore([
        TaskModel(
          id: 'later',
          title: 'Later review',
          dueAt: _testDay.add(const Duration(hours: 4)),
        ),
        TaskModel(
          id: 'early',
          title: 'Earlier review',
          dueAt: _testDay.add(const Duration(hours: 1)),
          reminderAt: _testDay.add(const Duration(minutes: 30)),
        ),
        TaskModel(id: 'any', title: 'Read anytime', dueDate: _testDay),
      ]);
      await _pump(tester, store, notifications: true);
      expect(find.text('0 of 3 completed'), findsOneWidget);
      expect(find.text('Quick add'), findsNothing);
      expect(
        tester.getTopLeft(_task('early')).dy,
        lessThan(tester.getTopLeft(_task('later')).dy),
      );
      expect(
        tester.getTopLeft(_task('later')).dy,
        lessThan(tester.getTopLeft(_task('any')).dy),
      );
      final bells = find.byIcon(Icons.notifications_none_rounded);
      expect(bells, findsOneWidget);
      expect(
        find.descendant(of: _task('early'), matching: bells),
        findsOneWidget,
      );

      final delayedCompletion = store.completing = Completer<void>();
      store.failMutation = true;
      await _tap(tester, _check('early'));
      expect(find.text('1 of 3 completed'), findsOneWidget);
      expect(store.rows['early']!.isCompleted, isFalse);
      delayedCompletion.complete();
      store.completing = null;
      await tester.pumpAndSettle();
      expect(find.text('0 of 3 completed'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      store.failMutation = false;
      await _tap(tester, find.text('Retry'));
      await _tap(tester, _check('later'));
      expect(find.text('2 of 3 completed'), findsOneWidget);
      expect(find.text('Task details'), findsNothing);
      await _tap(tester, find.text('Undo'));
      expect(store.rows['early']!.isCompleted, isFalse);
      expect(store.rows['later']!.isCompleted, isTrue);
      expect(find.text('1 of 3 completed'), findsOneWidget);
      await _tap(tester, find.text('Undo'));
      expect(store.rows['later']!.isCompleted, isFalse);
      await _tap(tester, find.text('Completed').first);
      expect(find.text('No completed tasks yet.'), findsOneWidget);
      expect(find.text('0 of 3 completed'), findsOneWidget);
      expect(find.text('No tasks for today'), findsNothing);
      expect(store.loads, 1);
    },
  );

  testWidgets(
    'large lists are lazy and the fixed Add Task action stays accessible',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.reset);
      final store = _TasksStore([
        for (var i = 0; i < 80; i++)
          TaskModel(
            id: 'row-$i',
            title: 'Revision task $i',
            dueAt: DateTime(2031, 8, 3, 10, i),
          ),
      ]);
      await _pump(tester, store);
      expect(_task('row-79'), findsNothing);
      await tester.scrollUntilVisible(_task('row-79'), 440, maxScrolls: 25);
      expect(_task('row-79').hitTestable(), findsOneWidget);
      expect(_button('Add Task').hitTestable(), findsOneWidget);
      await _tap(tester, _openRow('row-79'));
      expect(find.text('Revision task 79'), findsOneWidget);
      await _tap(tester, find.byTooltip('Back'));
      expect(_task('row-79').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'recent labels cross the year boundary and Add keeps the selected date',
    (tester) async {
      final clock = DateTime(2032, 1, 1, 10);
      final store = _TasksStore();
      await _pump(tester, store, clock: () => clock);
      final dates = MaterialLocalizations.of(
        tester.element(find.byType(TasksScreen)),
      );
      await _tap(
        tester,
        find.bySemanticsLabel(dates.formatFullDate(DateTime(2031, 12, 31))),
      );
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('December 2031'), findsOneWidget);
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), 'Review');
      await _tap(tester, _button('Save Task'));
      expect(find.text('Choose today or a future date.'), findsOneWidget);
      expect(store.saves, 0);
      await _tap(tester, find.text('Date'));
      expect(find.text('Date & time'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Back'));
      await _tap(tester, find.text('Discard'));
      await _tap(
        tester,
        find.bySemanticsLabel(dates.formatFullDate(DateTime(2032, 1, 2))),
      );
      expect(find.text('Tomorrow'), findsOneWidget);
      expect(find.text('January 2032'), findsOneWidget);
    },
  );

  for (final (width, theme) in [
    (360.0, ThemeMode.light),
    (390.0, ThemeMode.dark),
    (430.0, ThemeMode.light),
  ]) {
    testWidgets(
      'Task details fits at ${width.toInt()} with large text and no notes',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 740);
        addTearDown(tester.view.reset);
        final title = List.filled(
          8,
          'Review material from the lecture',
        ).join(' ');
        await _pump(
          tester,
          _TasksStore([
            TaskModel(id: 'details', title: title, priority: TaskPriority.high),
          ]),
          initialTaskId: 'details',
          theme: theme,
          scale: 1.6,
        );
        expect(find.text('Task details'), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        expect(find.text('Notes'), findsNothing);
        expect(find.text('None'), findsOneWidget);
        expect(find.text('No date'), findsOneWidget);
        expect(find.text('High'), findsOneWidget);
        expect(_button('Mark Complete').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'details changes only the selected ID and can Undo or cancel deletion',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.reset);
      final time = _testDay.add(const Duration(hours: 2));
      final store = _TasksStore([
        TaskModel(id: 'first', title: 'Review notes', dueDate: _testDay),
        TaskModel(
          id: 'second',
          title: 'Review notes',
          dueDate: _testDay,
          dueAt: time,
          reminderAt: time.subtract(const Duration(minutes: 10)),
          description: 'Review definitions.\nCompare the examples.',
          priority: TaskPriority.low,
        ),
      ]);
      await _pump(tester, store, theme: ThemeMode.dark, scale: 1.4);
      await _tap(tester, find.text('Pending').first);
      await _tap(
        tester,
        find.descendant(
          of: _task('second'),
          matching: find.text('Review notes'),
        ),
      );
      expect(find.text('Task details'), findsOneWidget);
      expect(find.text('Pending').first, findsOneWidget);
      expect(find.text('10 min before'), findsOneWidget);
      expect(
        find.text('Review definitions.\nCompare the examples.'),
        findsOneWidget,
      );

      store.failMutation = true;
      await _tap(tester, _button('Mark Complete'));
      expect(store.rows['second']!.isCompleted, isFalse);
      expect(find.text('Pending').first, findsOneWidget);
      store.failMutation = false;
      await _tap(tester, find.text('Retry'));
      expect(store.rows['second']!.isCompleted, isTrue);
      expect(store.rows['second']!.completedAt, isNotNull);
      expect(store.rows['first']!.isCompleted, isFalse);
      expect(find.text('Completed').first, findsOneWidget);
      await _tap(tester, find.text('Undo'));
      expect(store.rows['second']!.completedAt, isNull);
      expect(find.text('Pending').first, findsOneWidget);

      await _tap(tester, find.byTooltip('Task options'));
      await _tap(tester, find.text('Delete Task'));
      expect(find.text('Delete task?'), findsOneWidget);
      expect(
        find.text('This will remove “Review notes” and its reminder.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Cancel'));
      expect(store.rows, hasLength(2));
      await _tap(tester, find.byTooltip('Task options'));
      await _tap(tester, find.text('Delete Task'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(store.rows, hasLength(2));
      store.failMutation = true;
      await _tap(tester, find.byTooltip('Task options'));
      await _tap(tester, find.text('Delete Task'));
      await _tap(tester, find.text('Delete Task'));
      expect(store.rows, hasLength(2));
      expect(find.text('Task details'), findsOneWidget);
      store.failMutation = false;
      await _tap(tester, find.text('Retry'));
      await _tap(tester, find.text('Delete Task'));
      expect(store.rows.keys, ['first']);
      expect(find.text('Task details'), findsNothing);
      expect(find.text('Pending').first, findsOneWidget);
      expect(_task('first'), findsOneWidget);
      expect(store.loads, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('denied Android reminder permission preserves the saved task', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var prompts = 0;
    messenger.setMockMethodCallHandler(TaskReminders.channel, (call) async {
      if (call.method == 'permission') {
        prompts++;
        return false;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(TaskReminders.channel, null),
    );
    final store = _TasksStore();
    await _pump(tester, store, notifications: true);
    await _tap(tester, find.text('Add Task'));
    expect(find.byType(BottomNavigationBar), findsNothing);
    await tester.enterText(_field(0), 'Review');
    final notes = List.filled(
      35,
      'Study the definitions and worked examples.',
    ).join('\n');
    await tester.enterText(_field(1), notes);
    await _tap(tester, find.text('Time'));
    await _tap(tester, _button('Set date & time'));
    await _tap(tester, find.text('Reminder'));
    await _tap(tester, _sheetOption('At task time'));
    await _tap(tester, _button('Set reminder'));
    await _tap(tester, _button('Save Task'));
    expect(prompts, 1);
    expect(store.rows.values.single.description, notes);
    expect(store.rows.values.single.reminderAt, store.rows.values.single.dueAt);
    expect(
      find.textContaining('Allow notifications in Android settings'),
      findsOneWidget,
    );
    debugDefaultTargetPlatformOverride = null;
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('week swipe scopes the list and Quick Add prefills that date', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(_testDay);
    final nextWeek = DateUtils.addDaysToDate(today, 7);
    final store = _TasksStore([
      TaskModel(id: 'today', title: 'Read today', dueDate: today),
      TaskModel(id: 'later', title: 'Read next week', dueDate: nextWeek),
    ]);
    await _pump(tester, store);
    expect(find.text('Read today'), findsOneWidget);
    expect(find.text('Read next week'), findsNothing);
    await tester.fling(find.text('Mon'), const Offset(-260, 0), 700);
    await tester.pumpAndSettle();
    expect(find.text('Read today'), findsNothing);
    expect(find.text('Read next week'), findsOneWidget);
    expect(store.loads, 1);

    final nextDay = DateUtils.addDaysToDate(nextWeek, -1);
    final localizations = MaterialLocalizations.of(
      tester.element(find.byType(TasksScreen)),
    );
    await _tap(
      tester,
      find.bySemanticsLabel(localizations.formatFullDate(nextDay)),
    );
    expect(find.text('No tasks for this day'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await _tap(tester, find.text('Review lecture notes'));
    expect(
      tester.widget<TextFormField>(_field(0)).controller!.text,
      'Review lecture notes',
    );
    await _tap(tester, find.text('Priority'));
    await _tap(tester, _sheetOption('None'));
    await _tap(tester, _button('Set priority'));
    await _tap(tester, _button('Save Task'));
    final saved = store.rows.values.singleWhere(
      (row) => row.title == 'Review lecture notes',
    );
    expect(saved.dueDate, nextDay);
    expect(saved.priority, TaskPriority.none);
    await _tap(tester, find.byTooltip('Open calendar'));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await _tap(tester, find.text('Cancel'));
    expect(find.text('Review lecture notes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('custom reminder remains usable above a tall phone keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final store = _TasksStore();
    await _pump(tester, store, theme: ThemeMode.dark);

    await _tap(tester, find.text('Add Task'));
    await tester.enterText(_field(0), 'Reminder keyboard test');
    await _tap(tester, find.text('Time'));
    await _setWheel(tester, 'Hours', 10);
    await _setWheel(tester, 'Minutes', 45);
    await _tap(tester, _button('Set date & time'));
    await _tap(tester, find.text('Reminder'));
    await _tap(tester, _sheetOption('Custom'));
    final input = find
        .descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextFormField),
        )
        .first;
    tester.view.viewInsets = const FakeViewPadding(bottom: 440);
    await tester.enterText(input, '15');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Apply'));
    await _tap(tester, _button('Set reminder'));
    await _tap(tester, _button('Save Task'));

    final task = store.rows.values.single;
    expect(task.dueAt?.toLocal(), DateTime(2031, 8, 3, 11, 45));
    expect(
      task.dueAt!.difference(task.reminderAt!),
      const Duration(minutes: 15),
    );
  });

  testWidgets(
    'bottom navigation returns to the same Tasks state without refetching',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => MainShell(navigationShell: shell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    name: RouteNames.home,
                    builder: (_, _) =>
                        const Scaffold(body: Text('Home fixture')),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/study',
                    builder: (_, _) =>
                        const Scaffold(body: Text('Study fixture')),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/tasks',
                    name: RouteNames.tasks,
                    builder: (_, _) => const TasksScreen(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/documents',
                    builder: (_, _) =>
                        const Scaffold(body: Text('Library fixture')),
                  ),
                ],
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      final store = _TasksStore([
        const TaskModel(id: 'pending', title: 'Read lecture'),
      ]);
      await _pump(tester, store, router: router);
      await _tap(tester, find.text('Tasks'));
      expect(find.text('Daily Tasks'), findsOneWidget);
      await _tap(tester, find.text('Completed').first);
      expect(find.text('No completed tasks yet.'), findsOneWidget);
      await _tap(tester, find.text('Library'));
      expect(find.text('Library fixture'), findsOneWidget);
      await _tap(tester, find.text('Tasks'));
      expect(find.text('No completed tasks yet.'), findsOneWidget);
      expect(store.loads, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('account changes discard an old in-flight task result', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({kNotificationPreferenceKey: false});
    final storage = StorageService(await SharedPreferences.getInstance());
    final selectedOwner = StateProvider<String?>((ref) => 'account-a');
    final first = _TasksStore([
      const TaskModel(id: 'a', title: 'Account A only'),
    ])..loading = Completer<void>();
    final second = _TasksStore([
      const TaskModel(id: 'b', title: 'Account B only'),
    ]);
    final container = ProviderContainer(
      overrides: [
        notificationPreferenceProvider.overrideWith(
          (_) => NotificationPreferenceNotifier(storage),
        ),
        tasksOwnerProvider.overrideWith((ref) => ref.watch(selectedOwner)),
        tasksRepositoryProvider.overrideWith(
          (ref) =>
              ref.watch(tasksOwnerProvider) == 'account-a' ? first : second,
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: TasksScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Loading tasks...'), findsOneWidget);
    container.read(selectedOwner.notifier).state = 'account-b';
    await tester.pumpAndSettle();
    expect(_task('b'), findsOneWidget);
    first.loading!.complete();
    await tester.pumpAndSettle();
    expect(_task('a'), findsNothing);
    expect(_task('b'), findsOneWidget);
    container.read(selectedOwner.notifier).state = null;
    await tester.pumpAndSettle();
    expect(_task('b'), findsNothing);
    expect(second.loads, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'existing past deadlines open safely and date removal clears both times',
    (tester) async {
      final old = DateTime(_testDay.year, _testDay.month - 4, _testDay.day, 15);
      final store = _TasksStore([
        TaskModel(
          id: 'old',
          title: 'Past deadline',
          dueDate: DateUtils.dateOnly(old),
          dueAt: old,
          reminderAt: old.subtract(const Duration(hours: 1)),
        ),
      ]);
      await _pump(tester, store, initialTaskId: 'old');
      expect(find.text('Task details'), findsOneWidget);
      expect(find.text('Past deadline'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      await _tap(tester, find.text('Edit Task'));
      await _tap(tester, find.text('Date'));
      expect(find.text('Date & time'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.enterText(_field(0), 'Retained old deadline');
      await _tap(tester, _button('Save Changes'));
      expect(store.rows['old']!.dueAt, old);
      expect(store.rows['old']!.reminderAt, isNotNull);

      await _tap(tester, find.text('Edit Task'));
      await _tap(tester, find.byTooltip('More task settings'));
      await _tap(tester, find.text('Remove due date'));
      expect(find.text('No date'), findsOneWidget);
      await _tap(tester, _button('Save Changes'));
      expect(store.rows['old']!.dueDate, isNull);
      expect(store.rows['old']!.dueAt, isNull);
      expect(store.rows['old']!.reminderAt, isNull);
      expect(find.textContaining('overdue task'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'expired due time is rejected and an elapsed reminder is revalidated on save',
    (tester) async {
      var now = _testDay;
      final store = _TasksStore();
      await _pump(tester, store, clock: () => now);
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), 'Read');
      await _tap(tester, find.text('Time'));
      await _setWheel(tester, 'Hours', 8);
      await _tap(tester, _button('Set date & time'));
      expect(find.text('Choose a time that is still ahead.'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      await _tap(tester, find.text('Reminder'));
      expect(find.text('Set a task time to enable reminders.'), findsOneWidget);
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'At task time'))
            .enabled,
        isFalse,
      );
      await _tap(tester, _sheetOption('None'));
      await _tap(tester, _button('Set reminder'));
      await _tap(tester, find.text('Time'));
      await _tap(tester, _button('Set date & time'));
      await _tap(tester, find.text('Reminder'));
      await _tap(tester, _sheetOption('10 minutes before'));
      await _tap(tester, _button('Set reminder'));
      expect(find.text('10 min before'), findsOneWidget);
      now = now.add(const Duration(minutes: 22));
      await _tap(tester, _button('Save Task'));
      expect(
        find.textContaining('That reminder time has passed'),
        findsOneWidget,
      );
      expect(store.rows, isEmpty);
      await _tap(tester, find.text('Reminder'));
      await _tap(tester, _sheetOption('None'));
      await _tap(tester, _button('Set reminder'));
      await _tap(tester, _button('Save Task'));
      expect(store.rows.values.single.title, 'Read');
      expect(store.rows.values.single.reminderAt, isNull);
    },
  );

  testWidgets(
    'reminder presets and custom duration save exact offsets from the task time',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final store = _TasksStore();
      await _pump(tester, store);
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), 'Scheduled reading');
      await _tap(tester, find.text('Date'));
      final drawableDate = DateUtils.addDaysToDate(_testDay, 2);
      await _tap(tester, find.byTooltip('Next week'));
      final dates = MaterialLocalizations.of(
        tester.element(find.text('Date & time')),
      );
      await _tap(
        tester,
        find.bySemanticsLabel(dates.formatFullDate(drawableDate)),
      );
      await _tap(tester, _button('Set date & time'));
      await _tap(tester, find.text('Time'));
      await _tap(tester, _button('Set date & time'));
      for (final label in [
        'At task time',
        '10 minutes before',
        '30 minutes before',
        '1 hour before',
      ]) {
        await _tap(tester, find.text('Reminder'));
        final option = _sheetOption(label);
        expect(tester.widget<ListTile>(option).enabled, isTrue);
        await _tap(tester, option);
        await _tap(tester, _button('Set reminder'));
        await _tap(tester, find.text('Reminder'));
        expect(tester.widget<ListTile>(_sheetOption(label)).selected, isTrue);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await _tap(tester, find.text('Reminder'));
      await _tap(tester, _sheetOption('Custom'));
      final input = find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextFormField),
          )
          .first;
      await tester.enterText(input, '0');
      await _tap(tester, find.text('Apply'));
      expect(find.text('Enter a positive whole number.'), findsOneWidget);
      await tester.enterText(input, '1');
      await _tap(tester, find.text('Minutes'));
      await _tap(tester, find.text('Days').last);
      await _tap(tester, find.text('Apply'));
      await _tap(tester, _button('Set reminder'));
      await _tap(tester, _button('Save Task'));
      final saved = store.rows.values.single;
      expect(saved.dueDate, drawableDate);
      expect(
        saved.dueAt!.difference(saved.reminderAt!),
        const Duration(days: 1),
      );
      expect(find.text('Scheduled reading'), findsOneWidget);
      expect(
        find.text('Task created. Reminders are off in Settings.'),
        findsOneWidget,
      );
      debugDefaultTargetPlatformOverride = null;
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'create, reload, edit, complete, reopen and delete a task through the screen',
    (tester) async {
      final store = _TasksStore();
      await _pump(tester, store);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('No tasks for today'), findsOneWidget);
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), '  ');
      expect(find.text('Enter a task title.'), findsNothing);
      await _tap(tester, _button('Save Task'));
      expect(find.text('Enter a task title.'), findsOneWidget);
      expect(store.saves, 0);
      await tester.enterText(_field(0), '  Finish reading  ');
      await tester.enterText(_field(1), 'Read two sections');
      await _tap(tester, find.text('Priority'));
      await _tap(tester, _sheetOption('High'));
      await _tap(tester, _button('Set priority'));
      await _tap(tester, _button('Save Task'));
      final id = store.rows.keys.single;
      expect(store.rows[id]!.title, 'Finish reading');
      expect(store.rows[id]!.priority, TaskPriority.high);
      expect(find.text('0 of 1 completed'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(tester, store);
      expect(_task(id), findsOneWidget);
      await _tap(tester, find.text('Finish reading'));
      expect(find.text('Task details'), findsOneWidget);
      await _tap(tester, find.text('Edit Task'));
      expect(find.text('Edit Task'), findsOneWidget);

      await tester.enterText(_field(0), 'Discarded');
      await _tap(tester, find.byTooltip('Back'));
      await _tap(tester, find.text('Keep editing'));
      expect(find.text('Discarded'), findsOneWidget);
      await _tap(tester, find.byTooltip('Back'));
      await _tap(tester, find.text('Discard'));
      expect(store.rows[id]!.title, 'Finish reading');
      await _tap(tester, find.byTooltip('Back'));
      await _openTaskAction(tester, id, 'Edit Task');
      await tester.enterText(_field(0), 'Updated notes');
      await tester.enterText(_field(1), '');
      await _tap(tester, find.byTooltip('More task settings'));
      await _tap(tester, find.text('Edit category'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Category (optional)'),
        '',
      );
      await _tap(tester, find.text('Apply'));
      await _tap(tester, find.text('Priority'));
      await _tap(tester, _sheetOption('Low'));
      await _tap(tester, _button('Set priority'));
      await _tap(tester, _button('Save Changes'));
      expect(store.rows.length, 1);
      expect(store.rows[id]!.title, 'Updated notes');
      expect(store.rows[id]!.description, isNull);
      expect(store.rows[id]!.assignedCategory, isNull);
      expect(store.rows[id]!.priority, TaskPriority.low);
      await _tap(tester, find.byTooltip('Back'));
      await _tap(tester, find.text('Pending').first);
      await _tap(tester, _check(id));
      expect(_task(id), findsNothing);
      expect(find.text('1 of 1 completed'), findsOneWidget);
      expect(find.text('No pending tasks.'), findsOneWidget);
      expect(store.rows[id]!.completedAt, isNotNull);
      await _tap(tester, find.text('Undo'));
      expect(store.rows[id]!.isCompleted, isFalse);
      expect(_task(id), findsOneWidget);
      await _tap(tester, _check(id));
      await _tap(tester, find.text('Completed').first);
      expect(_task(id), findsOneWidget);
      await _tap(tester, _check(id));
      expect(find.text('No completed tasks yet.'), findsOneWidget);
      expect(find.text('0 of 1 completed'), findsOneWidget);
      await _tap(tester, find.text('All'));
      await _openTaskAction(tester, id, 'Delete Task');
      await _tap(tester, find.text('Cancel'));
      expect(store.rows.containsKey(id), isTrue);
      await _tap(tester, find.byTooltip('Back'));
      await _openTaskAction(tester, id, 'Delete Task');
      await _tap(tester, find.text('Delete Task'));
      expect(store.rows, isEmpty);
      expect(find.text('No tasks for today'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(store.loads, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'retry preserves the draft and its id after a failed, repeated submission',
    (tester) async {
      final store = _TasksStore()..unavailable = true;
      await _pump(tester, store);
      expect(find.text('Couldn’t load tasks'), findsOneWidget);
      expect(find.text('No tasks yet'), findsNothing);
      store.unavailable = false;
      await _tap(tester, find.text('Try Again'));
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), 'Keep my title');
      store.saving = Completer<void>();
      store.failMutation = true;
      final save = tester.widget<AppButton>(_button('Save Task')).onPressed!;
      for (var index = 0; index < 10; index++) {
        save();
      }
      await tester.pump();
      expect(store.saves, 1);
      expect(store.rows, isEmpty);
      store.saving!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Keep my title'), findsOneWidget);
      expect(
        find.textContaining('Task storage is unavailable'),
        findsOneWidget,
      );
      store.failMutation = false;
      await _tap(tester, _button('Save Task'));
      expect(store.rows.length, 1);
      expect(store.saveIds.toSet(), hasLength(1));
      final id = store.rows.keys.single;
      store.failMutation = true;
      await _tap(tester, _check(id));
      expect(tester.widget<Checkbox>(_check(id)).value, isFalse);
      expect(store.rows[id]!.isCompleted, isFalse);
      await _openTaskAction(tester, id, 'Edit Task');
      await tester.enterText(_field(0), 'Unsaved edit');
      await _tap(tester, _button('Save Changes'));
      expect(find.text('Unsaved edit'), findsOneWidget);
      expect(store.rows[id]!.title, 'Keep my title');
      await _tap(tester, find.byTooltip('Back'));
      await _tap(tester, find.text('Discard'));
      await _tap(tester, find.byTooltip('Back'));
      await _openTaskAction(tester, id, 'Delete Task');
      await _tap(tester, find.text('Delete Task'));
      expect(store.rows.containsKey(id), isTrue);
      expect(find.text('Task details'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('clock rollover changes today without another fetch', (
    tester,
  ) async {
    var clock = DateTime(2031, 8, 3, 23, 59, 59);
    final due = DateUtils.dateOnly(clock);
    final store = _TasksStore([
      TaskModel(id: 'dated', title: 'Due Friday', dueDate: due),
    ]);
    await _pump(tester, store, clock: () => clock);
    expect(find.text('0 of 1 completed'), findsOneWidget);
    expect(find.textContaining('overdue task'), findsNothing);
    clock = clock.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('No tasks for today'), findsOneWidget);
    expect(find.text('Due Friday'), findsNothing);
    await _tap(tester, find.text('Completed').first);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('No completed tasks yet.'), findsOneWidget);
    expect(store.loads, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'header Back returns through the existing router and reopening retains state',
    (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            name: RouteNames.home,
            builder: (context, _) => Scaffold(
              body: TextButton(
                onPressed: () => context.push('/tasks'),
                child: const Text('Open tasks'),
              ),
            ),
          ),
          GoRoute(
            path: '/tasks',
            name: RouteNames.tasks,
            builder: (_, _) => const TasksScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);
      final store = _TasksStore();
      await _pump(tester, store, router: router);
      await _tap(tester, find.text('Open tasks'));
      await _tap(tester, find.byTooltip('Back'));
      expect(find.text('Open tasks'), findsOneWidget);
      await _tap(tester, find.text('Open tasks'));
      expect(find.text('Daily Tasks'), findsOneWidget);
      expect(store.loads, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final width in [320.0, 360.0, 390.0, 430.0]) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets(
        'long task content and editor fit at $width in ${theme.name} with large text',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 700);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final title = List.filled(8, 'Long assigned chapter title').join(' ');
          final category = List.filled(7, 'Literature').join(' ');
          await _pump(
            tester,
            _TasksStore([
              TaskModel(
                id: 'long',
                title: title,
                category: category,
                description: List.filled(
                  10,
                  'Notes from the source text.',
                ).join(' '),
                dueDate: _testDay,
                dueAt: _testDay.add(const Duration(hours: 3)),
                reminderAt: _testDay.add(const Duration(hours: 1)),
              ),
              const TaskModel(id: 'last', title: 'Final task'),
            ]),
            theme: theme,
            scale: 1.6,
          );
          await tester.scrollUntilVisible(_task('last'), 240);
          await _openTaskAction(tester, 'last', 'Edit Task');
          expect(find.text('Edit Task'), findsOneWidget);
          await _tap(tester, find.byTooltip('Back'));
          await _tap(tester, find.byTooltip('Back'));
          if (_task('long').evaluate().isEmpty) {
            await tester.scrollUntilVisible(_task('long'), -240);
          }
          await _openTaskAction(tester, 'long', 'Edit Task');
          await tester.ensureVisible(find.byTooltip('More task settings'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}
