import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/services/study_push.dart';
import '../../domain/services/study_reminders.dart';
import '../providers/study_plan_provider.dart';
import '../providers/study_progress_provider.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';

class StudyReminderCoordinator extends ConsumerStatefulWidget {
  const StudyReminderCoordinator({
    super.key,
    required this.router,
    required this.child,
  });
  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<StudyReminderCoordinator> createState() =>
      _StudyReminderCoordinatorState();
}

class _StudyReminderCoordinatorState
    extends ConsumerState<StudyReminderCoordinator>
    with WidgetsBindingObserver {
  bool _opening = false;
  Timer? _refreshTimer;
  Timer? _preparationTimer;
  int _reconciliation = 0;
  String? _policyOwner;
  String? _policyTimezone;
  VoidCallback? _removeQuizProgressListener;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startProgressRefresh();
    if (studyPushSupported) {
      _removeQuizProgressListener = listenForStudyQuizProgress((owner) {
        if (mounted && ref.read(authNotifierProvider).valueOrNull?.id == owner) {
          _refreshProgress();
        }
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _schedule();
      });
    }
    if (!StudyReminders.supported) return;
    StudyReminders.channel.setMethodCallHandler((call) async {
      if (call.method == 'tapAvailable') await _openPending();
      if (call.method == 'quizSaved') _refreshProgress();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _schedule();
      _openPending();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _preparationTimer?.cancel();
    _removeQuizProgressListener?.call();
    WidgetsBinding.instance.removeObserver(this);
    if (StudyReminders.supported) {
      StudyReminders.channel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  void _startProgressRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => _refreshProgress(),
    );
  }

  void _refreshProgress() {
    if (!mounted || ref.read(authNotifierProvider).valueOrNull?.id == null) {
      return;
    }
    ref.invalidate(calendarEventsProvider);
    ref.invalidate(studyProgressProvider);
    ref.invalidate(notificationsListProvider);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshProgress();
      _startProgressRefresh();
      _policyTimezone = null;
      if (studyPushSupported) {
        _schedule();
        return;
      }
      _schedule();
      _openPending();
    } else {
      _refreshTimer?.cancel();
      _preparationTimer?.cancel();
      _preparationTimer = null;
    }
  }

  Future<void> _schedule() async {
    final current = ++_reconciliation;
    final auth = ref.read(authNotifierProvider);
    if (auth.isLoading || auth.hasError) return;
    try {
      final owner = auth.valueOrNull?.id;
      // Cancel the prior account's local registrations before any remote call.
      if (StudyReminders.supported) await StudyReminders.setOwner(owner);
      if (studyPushSupported && _policyOwner != owner) {
        await syncStudyPush(
          ref.read(dioClientProvider).dio,
          owner,
          owner != null && ref.read(notificationPreferenceProvider),
        );
      }
      if (owner != null) {
        final zone = await StudyReminders.timezone();
        if (_policyOwner != owner || _policyTimezone != zone) {
          final enabled = await ref
              .read(studyPlanApiProvider)
              .syncDeliveryTimezone(
                zone,
                initialEnabled: ref.read(notificationPreferenceProvider),
              );
          if (!mounted ||
              current != _reconciliation ||
              ref.read(authNotifierProvider).valueOrNull?.id != owner) {
            return;
          }
          _policyOwner = owner;
          _policyTimezone = zone;
          if (ref.read(notificationPreferenceProvider) != enabled) {
            ref
                .read(notificationPreferenceProvider.notifier)
                .setNotifications(enabled, syncRemote: false);
            return;
          }
        }
      } else {
        _policyOwner = null;
        _policyTimezone = null;
      }
      if (studyPushSupported) {
        await syncStudyPush(
          ref.read(dioClientProvider).dio,
          owner,
          owner != null && ref.read(notificationPreferenceProvider),
        );
        return;
      }
      final enabled = owner != null && ref.read(notificationPreferenceProvider);
      final events = enabled
          ? await ref.read(calendarEventsProvider.future)
          : null;
      if (mounted && current == _reconciliation) {
        await StudyReminders.reconcile(events ?? [], enabled: enabled);
      }
    } catch (_) {
      // Existing alarms stay registered if the backend is offline.
    }
  }

  Future<void> _openPending() async {
    if (_opening ||
        !mounted ||
        ref.read(authNotifierProvider).valueOrNull == null) {
      return;
    }
    _opening = true;
    try {
      final pending = await StudyReminders.channel.invokeMethod<String>(
        'pendingTap',
      );
      final parts = pending?.split('/');
      if (!mounted ||
          parts == null ||
          (parts.length != 2 && parts.length != 3) ||
          ref.read(authNotifierProvider).valueOrNull == null) {
        return;
      }
      final route = '/study-plans/${parts[0]}/sessions/${parts[1]}';
      final current = widget.router.routeInformationProvider.value.uri;
      final question = parts.length == 3 ? parts[2] : null;
      final path = {'planId': parts[0], 'sessionId': parts[1]};
      final query = {'notification': '1', if (question != null) 'question': question};
      if (current.path == route) {
        if (current.queryParameters['notification'] == '1' &&
            current.queryParameters['question'] == question) {
          await StudyReminders.channel.invokeMethod<void>('ackTap', pending);
        } else {
          widget.router.pushReplacementNamed('studySession',
            pathParameters: path, queryParameters: query);
        }
      } else {
        widget.router.pushNamed('studySession',
          pathParameters: path, queryParameters: query);
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(calendarEventsProvider, (_, current) {
      if (current.isLoading) return;
      final preparing = current.valueOrNull?.any((event) => event.contentState == 'preparing') ?? false;
      if (preparing) {
        _preparationTimer ??= Timer.periodic(Duration(seconds: StudyReminders.supported ? 2 : 5), (_) {
          if (!ref.read(calendarEventsProvider).isLoading) ref.invalidate(calendarEventsProvider);
        });
      } else {
        _preparationTimer?.cancel();
        _preparationTimer = null;
      }
    });
    if (studyPushSupported) {
      ref.listen(
        authNotifierProvider.select(
          (state) => (state.isLoading, state.valueOrNull?.id),
        ),
        (_, _) => _schedule(),
      );
      ref.listen(notificationPreferenceProvider, (_, _) => _schedule());
    }
    if (StudyReminders.supported) {
      ref.listen(authNotifierProvider, (previous, current) {
        if (previous?.valueOrNull?.id != current.valueOrNull?.id ||
            previous?.isLoading != current.isLoading) {
          ref.invalidate(calendarEventsProvider);
          _schedule();
          _openPending();
        }
      });
      ref.listen(notificationPreferenceProvider, (_, _) => _schedule());
      ref.listen(calendarEventsProvider, (_, current) {
        if (current.hasValue) _schedule();
      });
    }
    return widget.child;
  }
}
