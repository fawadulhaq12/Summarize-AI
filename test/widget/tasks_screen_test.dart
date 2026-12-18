import 'dart:async';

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
}) async {
  SharedPreferences.setMockInitialValues({kNotificationPreferenceKey: false});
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
              home: const TasksScreen(),
            ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _field(int index) => find.byType(TextFormField).at(index);
Finder _button(String label) => find.widgetWithText(AppButton, label);
Finder _task(String id) => find.byKey(ValueKey(id));
Finder _check(String id) =>
    find.descendant(of: _task(id), matching: find.byType(Checkbox));
Finder _menu(String id) => find.descendant(
  of: _task(id),
  matching: find.byType(PopupMenuButton<String>),
);

void main() {
  testWidgets('reminder time entry fits above a tall phone keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    addTearDown(tester.view.reset);
    final store = _TasksStore();
    await _pump(tester, store, theme: ThemeMode.dark);

    await _tap(tester, find.text('Add Task'));
    await tester.enterText(_field(0), 'Reminder keyboard test');
    await _tap(tester, find.text('Add Reminder'));
    await _tap(tester, find.byTooltip('Switch to text input mode'));
    final picker = find.byType(TimePickerDialog);
    final fields = find.descendant(
      of: picker,
      matching: find.byType(TextFormField),
    );
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.first, '11');
    tester.view.viewInsets = const FakeViewPadding(bottom: 535);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.enterText(fields.last, '45');
    await _tap(tester, find.widgetWithText(TextButton, 'OK'));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await _tap(tester, _button('Create Task'));

    expect(
      store.rows.values.single.reminderAt?.toLocal(),
      DateTime(2031, 8, 3, 23, 45),
    );
    expect(tester.takeException(), isNull);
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
      await _tap(tester, find.text('Completed'));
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
    final selectedOwner = StateProvider<String?>((ref) => 'account-a');
    final first = _TasksStore([
      const TaskModel(id: 'a', title: 'Account A only'),
    ])..loading = Completer<void>();
    final second = _TasksStore([
      const TaskModel(id: 'b', title: 'Account B only'),
    ]);
    final container = ProviderContainer(
      overrides: [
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
      await _pump(tester, store);
      await _tap(tester, _menu('old'));
      await _tap(tester, find.text('Edit'));
      await _tap(tester, find.textContaining('Due:'));
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await _tap(tester, find.text('Cancel'));
      await tester.enterText(_field(0), 'Retained old deadline');
      await _tap(tester, _button('Save Changes'));
      expect(store.rows['old']!.dueAt, old);
      expect(store.rows['old']!.reminderAt, isNotNull);

      await _tap(tester, _menu('old'));
      await _tap(tester, find.text('Edit'));
      await _tap(tester, find.byTooltip('Date and reminder options'));
      await _tap(tester, find.text('Remove due date'));
      await _tap(tester, _button('Save Changes'));
      expect(store.rows['old']!.dueDate, isNull);
      expect(store.rows['old']!.dueAt, isNull);
      expect(store.rows['old']!.reminderAt, isNull);
      expect(find.textContaining('overdue task'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'past reminder time fails validation and can be removed without losing the task',
    (tester) async {
      final now = DateTime(_testDay.year, _testDay.month, _testDay.day, 15);
      final store = _TasksStore();
      await _pump(tester, store, clock: () => now);
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), 'Keep schedule draft');
      await _tap(tester, find.text('Add Reminder'));
      expect(find.byType(TimePickerDialog), findsOneWidget);
      await _tap(tester, find.text('OK'));
      await _tap(tester, _button('Create Task'));
      expect(
        find.text('Choose a future reminder or remove it.'),
        findsOneWidget,
      );
      expect(store.rows, isEmpty);
      await _tap(tester, find.byTooltip('Date and reminder options'));
      await _tap(tester, find.text('Remove reminder'));
      await _tap(tester, _button('Create Task'));
      expect(store.rows.values.single.title, 'Keep schedule draft');
      expect(store.rows.values.single.reminderAt, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'valid future deadline and reminder times save from the existing editor',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final store = _TasksStore();
      await _pump(tester, store);
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), 'Scheduled reading');
      await _tap(tester, find.text('Add Reminder'));
      await _tap(tester, find.text('OK'));
      await _tap(tester, find.byTooltip('Date and reminder options'));
      await _tap(tester, find.text('Set due time'));
      await _tap(tester, find.text('OK'));
      await _tap(tester, _button('Create Task'));
      final saved = store.rows.values.single;
      expect(
        saved.dueAt,
        DateTime(_testDay.year, _testDay.month, _testDay.day, 12),
      );
      expect(saved.reminderAt, saved.dueAt);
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
      expect(find.text('0 of 0 tasks completed'), findsOneWidget);
      expect(find.text('No tasks yet'), findsOneWidget);
      await _tap(tester, find.text('Add Task'));
      await tester.enterText(_field(0), '  ');
      expect(find.text('Enter a task title.'), findsNothing);
      await _tap(tester, _button('Create Task'));
      expect(find.text('Enter a task title.'), findsOneWidget);
      expect(store.saves, 0);
      await tester.enterText(_field(0), '  Finish reading  ');
      await tester.enterText(_field(1), 'Read two sections');
      await tester.enterText(_field(2), 'Physics');
      await _tap(tester, find.widgetWithText(ChoiceChip, 'High'));
      await _tap(tester, _button('Create Task'));
      final id = store.rows.keys.single;
      expect(store.rows[id]!.title, 'Finish reading');
      expect(store.rows[id]!.priority, TaskPriority.high);
      expect(find.text('0 of 1 tasks completed'), findsOneWidget);
      expect(find.text('Next Up'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(tester, store);
      expect(_task(id), findsOneWidget);
      await _tap(tester, find.byIcon(Icons.play_circle_fill_rounded));
      expect(find.text('Edit Task'), findsOneWidget);
      expect(find.text('Physics'), findsWidgets);
      await tester.enterText(_field(0), 'Discarded');
      await _tap(tester, find.byTooltip('Close'));
      expect(store.rows[id]!.title, 'Finish reading');
      await _tap(tester, _menu(id));
      await _tap(tester, find.text('Edit'));
      await tester.enterText(_field(0), 'Updated notes');
      await tester.enterText(_field(1), '');
      await tester.enterText(_field(2), '');
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Low'));
      await _tap(tester, _button('Save Changes'));
      expect(store.rows.length, 1);
      expect(store.rows[id]!.title, 'Updated notes');
      expect(store.rows[id]!.description, isNull);
      expect(store.rows[id]!.assignedCategory, isNull);
      expect(store.rows[id]!.priority, TaskPriority.low);
      await _tap(tester, find.text('Pending'));
      await _tap(tester, _check(id));
      expect(_task(id), findsNothing);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('No pending tasks.'), findsOneWidget);
      expect(store.rows[id]!.completedAt, isNotNull);
      await _tap(tester, find.text('Completed'));
      expect(_task(id), findsOneWidget);
      await _tap(tester, _check(id));
      expect(find.text('No completed tasks yet.'), findsOneWidget);
      expect(find.text('0 of 1 tasks completed'), findsOneWidget);
      await _tap(tester, find.text('All'));
      await _tap(tester, _menu(id));
      await _tap(tester, find.text('Delete'));
      await _tap(tester, find.text('Cancel'));
      expect(store.rows.containsKey(id), isTrue);
      await _tap(tester, _menu(id));
      await _tap(tester, find.text('Delete'));
      await _tap(tester, find.text('Delete'));
      expect(store.rows, isEmpty);
      expect(find.text('No tasks yet'), findsOneWidget);
      expect(find.text('0 of 0 tasks completed'), findsOneWidget);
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
      final save = tester.widget<AppButton>(_button('Create Task')).onPressed!;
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
      await _tap(tester, _button('Create Task'));
      expect(store.rows.length, 1);
      expect(store.saveIds.toSet(), hasLength(1));
      final id = store.rows.keys.single;
      store.failMutation = true;
      await _tap(tester, _check(id));
      expect(tester.widget<Checkbox>(_check(id)).value, isFalse);
      expect(store.rows[id]!.isCompleted, isFalse);
      await _tap(tester, _menu(id));
      await _tap(tester, find.text('Edit'));
      await tester.enterText(_field(0), 'Unsaved edit');
      await _tap(tester, _button('Save Changes'));
      expect(find.text('Unsaved edit'), findsOneWidget);
      expect(store.rows[id]!.title, 'Keep my title');
      await _tap(tester, find.byTooltip('Close'));
      await _tap(tester, _menu(id));
      await _tap(tester, find.text('Delete'));
      await _tap(tester, find.text('Delete'));
      expect(store.rows.containsKey(id), isTrue);
      expect(_task(id), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'clock rollover refreshes progress, overdue count and Next Up without another fetch',
    (tester) async {
      var clock = DateTime(2031, 8, 3, 23, 59, 59);
      final due = DateUtils.dateOnly(clock);
      final store = _TasksStore([
        TaskModel(id: 'dated', title: 'Due Friday', dueDate: due),
        const TaskModel(
          id: 'undated',
          title: 'Organize notes',
          priority: TaskPriority.high,
        ),
      ]);
      await _pump(tester, store, clock: () => clock);
      expect(find.text('0 of 1 tasks completed'), findsOneWidget);
      expect(find.textContaining('overdue task'), findsNothing);
      clock = clock.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('0 of 0 tasks completed'), findsOneWidget);
      expect(find.textContaining('You have 1 overdue task.'), findsOneWidget);
      await _tap(tester, find.text('Completed'));
      expect(find.textContaining('You have 1 overdue task.'), findsOneWidget);
      expect(find.text('0 of 0 tasks completed'), findsOneWidget);
      expect(store.loads, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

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
          await _tap(tester, _menu('last'));
          await _tap(tester, find.text('Edit'));
          expect(find.text('Edit Task'), findsOneWidget);
          await _tap(tester, find.byTooltip('Close'));
          await _tap(tester, _menu('long'));
          await _tap(tester, find.text('Edit'));
          await tester.ensureVisible(
            find.byTooltip('Date and reminder options'),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}
