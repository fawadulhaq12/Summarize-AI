import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../domain/services/task_reminders.dart';
import '../../../study_plan/domain/services/study_push.dart';
import '../providers/tasks_provider.dart';

class TaskReminderCoordinator extends ConsumerStatefulWidget {
  const TaskReminderCoordinator({
    super.key,
    required this.router,
    required this.child,
  });

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<TaskReminderCoordinator> createState() =>
      _TaskReminderCoordinatorState();
}

class _TaskReminderCoordinatorState
    extends ConsumerState<TaskReminderCoordinator>
    with WidgetsBindingObserver {
  bool _scheduled = false;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    if (!TaskReminders.supported && !studyPushSupported) return;
    WidgetsBinding.instance.addObserver(this);
    if (TaskReminders.supported) {
      TaskReminders.channel.setMethodCallHandler((call) async {
        if (call.method == 'tapAvailable') await _openPending();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _schedule();
      unawaited(_openPending());
    });
  }

  @override
  void dispose() {
    if (TaskReminders.supported || studyPushSupported) {
      WidgetsBinding.instance.removeObserver(this);
    }
    if (TaskReminders.supported) {
      TaskReminders.channel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _schedule();
    unawaited(_openPending());
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() async {
      _scheduled = false;
      if (!mounted) return;
      final auth = ref.read(authNotifierProvider);
      if (auth.isLoading || auth.hasError) return;
      final owner = auth.valueOrNull?.id;
      try {
        final state = owner == null ? null : ref.read(tasksNotifierProvider);
        final enabled =
            owner != null && ref.read(notificationPreferenceProvider);
        // Completion is optimistic. Keep the registered reminders until the
        // server accepts the change or the provider rolls it back.
        if (enabled && state!.busy.isNotEmpty) return;
        if (studyPushSupported) {
          if (!enabled || state!.hasLoaded) {
            await reconcileTaskPush(owner, {
              if (enabled)
                for (final task in state!.tasks)
                  if (!task.isCompleted && task.reminderAt != null)
                    task.id: task.reminderAt!.millisecondsSinceEpoch,
            });
          }
          return;
        }
        await TaskReminders.reconcile(
          owner,
          !enabled
              ? []
              : state!.hasLoaded
              ? state.tasks
              : null,
        );
      } catch (error) {
        developer.log(
          'Device task reminder reconciliation failed (${error.runtimeType})',
          name: 'TaskReminders',
        );
      }
    });
  }

  Future<void> _openPending() async {
    if (!TaskReminders.supported || !mounted || _opening) return;
    final owner = ref.read(tasksOwnerProvider);
    if (owner == null) return;
    _opening = true;
    try {
      final pending = await TaskReminders.channel
          .invokeMapMethod<String, dynamic>('consumeTap', owner);
      if (mounted && pending != null && ref.read(tasksOwnerProvider) == owner) {
        final id = pending['taskId'] as String;
        if (pending['complete'] == true) {
          widget.router.goNamed(
            RouteNames.tasks,
            queryParameters: {'taskId': id, 'completeTask': 'true'},
          );
        } else {
          final path = widget.router.namedLocation(
            RouteNames.taskDetails,
            pathParameters: {'taskId': id},
          );
          if (widget.router.routeInformationProvider.value.uri.path != path) {
            unawaited(widget.router.push<void>(path));
          }
        }
      }
    } catch (error) {
      developer.log(
        'Could not open a task reminder (${error.runtimeType})',
        name: 'TaskReminders',
      );
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (TaskReminders.supported || studyPushSupported) {
      ref.listen(authNotifierProvider, (previous, current) {
        if (previous?.valueOrNull?.id != current.valueOrNull?.id ||
            previous?.isLoading != current.isLoading) {
          _schedule();
          unawaited(_openPending());
        }
      });
      ref.listen(notificationPreferenceProvider, (_, _) => _schedule());
      if (ref.watch(tasksOwnerProvider) != null) {
        ref.listen(
          tasksNotifierProvider.select(
            (state) => (state.tasks, state.hasLoaded, state.busy.isEmpty),
          ),
          (_, _) => _schedule(),
        );
      }
    }
    return widget.child;
  }
}
