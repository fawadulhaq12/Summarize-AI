import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/services/study_push.dart';
import '../../domain/services/study_reminders.dart';
import '../providers/study_plan_provider.dart';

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
  int _reconciliation = 0;
  String? _policyOwner;
  String? _policyTimezone;

  @override
  void initState() {
    super.initState();
    if (studyPushSupported || StudyReminders.supported) {
      WidgetsBinding.instance.addObserver(this);
    }
    if (studyPushSupported) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _schedule();
      });
    }
    if (!StudyReminders.supported) return;
    StudyReminders.channel.setMethodCallHandler((call) async {
      if (call.method == 'tapAvailable') await _openPending();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _schedule();
      _openPending();
    });
  }

  @override
  void dispose() {
    if (studyPushSupported || StudyReminders.supported) {
      WidgetsBinding.instance.removeObserver(this);
    }
    if (StudyReminders.supported) {
      StudyReminders.channel.setMethodCallHandler(null);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _policyTimezone = null;
      if (studyPushSupported) {
        _schedule();
        return;
      }
      ref.invalidate(calendarEventsProvider);
      _schedule();
      _openPending();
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
        await syncStudyPush(ref.read(dioClientProvider).dio, owner,
            owner != null && ref.read(notificationPreferenceProvider));
      }
      if (owner != null) {
        final zone = await StudyReminders.timezone();
        if (_policyOwner != owner || _policyTimezone != zone) {
          final enabled = await ref
              .read(studyPlanApiProvider)
              .syncDeliveryTimezone(zone, initialEnabled: ref.read(notificationPreferenceProvider));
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
          parts?.length != 2 ||
          ref.read(authNotifierProvider).valueOrNull == null) {
        return;
      }
      final route = '/study-plans/${parts![0]}/sessions/${parts[1]}';
      if (widget.router.routeInformationProvider.value.uri.path == route) {
        return;
      }
      widget.router.pushNamed(
        'studySession',
        pathParameters: {'planId': parts[0], 'sessionId': parts[1]},
      );
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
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
