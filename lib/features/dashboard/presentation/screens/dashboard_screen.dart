import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/learning_category_icon.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/continue_activity_card.dart';
import '../widgets/dashboard_header.dart';
import '../widgets/learning_hero_card.dart';
import '../widgets/primary_feature_card.dart';
import '../../../study_plan/presentation/providers/study_plan_provider.dart';
import '../../../study_plan/domain/models/review_event_model.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

final homeClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with WidgetsBindingObserver {
  late DateTime _now;
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _now = ref.read(homeClockProvider)();
    WidgetsBinding.instance.addObserver(this);
    _startClock();
  }

  void _startClock() {
    _clockTimer?.cancel();
    final untilNextMinute =
        const Duration(minutes: 1) -
        Duration(
          seconds: _now.second,
          milliseconds: _now.millisecond,
          microseconds: _now.microsecond,
        );
    _clockTimer = Timer(untilNextMinute, () {
      setState(() => _now = ref.read(homeClockProvider)());
      _startClock();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _now = ref.read(homeClockProvider)());
      _startClock();
    } else {
      _clockTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refresh() async {
    await ref.read(dashboardDataProvider.notifier).refresh();
    if (!mounted) return;
    ref.invalidate(notificationsListProvider);
    ref.invalidate(calendarEventsProvider);
    try {
      await ref.read(calendarEventsProvider.future);
    } catch (_) {
      // The schedule area displays the request failure and a retry action.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dashboardAsync = ref.watch(dashboardDataProvider);
    final user = ref.watch(authNotifierProvider).valueOrNull;
    final eventsState = ref.watch(syncedStudyEventsProvider);
    final events = eventsState.valueOrNull ?? const <ReviewEventModel>[];
    final active =
        events
            .where(
              (event) =>
                  event.planStatus == 'active' &&
                  event.status != ReviewSessionStatus.cancelled,
            )
            .toList()
          ..sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    final next = active
        .where(
          (event) =>
              event.status != ReviewSessionStatus.completed &&
              event.status != ReviewSessionStatus.paused,
        )
        .firstOrNull;
    final plan = next ?? active.lastOrNull;
    final progress = StudyPlanSessionProgress.fromEvents(
      events.where((event) => event.planId == plan?.planId),
      countQuizQuestions: true,
    );

    return AppScaffold(
      body: dashboardAsync.when(
        loading: () =>
            const AppLoading(message: 'Loading your learning overview...'),
        error: (err, stack) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.read(dashboardDataProvider.notifier).refresh(),
        ),
        data: (data) {
          return RefreshIndicator(
            color: AppColors.strongAccent(colors),
            onRefresh: _refresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Header, greeting and account actions
                      DashboardHeader(
                        userName: data.userName,
                        avatarUrl: user?.avatarUrl,
                        now: _now,
                      ),
                      const SizedBox(height: 18),

                      // 2. Large Learning Hero Card ("Learn Smarter. Achieve More.")
                      LearningHeroCard(
                        onCtaPressed: () =>
                            context.pushNamed(RouteNames.summarize),
                      ),
                      const SizedBox(height: 22),

                      // 3. Section Header: Quick Actions (Enhanced Clarity)
                      Text(
                        'Quick Actions',
                        style: AppTypography.of(context).titleMedium!.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.onSurface,
                          fontSize: 18,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 4. Primary Features (Horizontal Row across all viewports)
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: PrimaryFeatureCard(
                                title: 'Summary',
                                category: LearningCategory.summary,
                                onTap: () =>
                                    context.pushNamed(RouteNames.summarize),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PrimaryFeatureCard(
                                title: 'Study Planner',
                                icon: Icons.calendar_month_rounded,
                                onTap: () => context.goNamed(RouteNames.study),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: PrimaryFeatureCard(
                                title: 'Task Manager',
                                category: LearningCategory.tasks,
                                onTap: () => context.goNamed(RouteNames.tasks),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),

                      // 5. Lightweight Secondary Area: Continue Studying
                      if (plan == null)
                        ContinueActivityCard(
                          title: eventsState.isLoading
                              ? 'Loading study plans…'
                              : eventsState.hasError
                              ? 'Study plans unavailable'
                              : 'No study plan yet',
                          subtitle: eventsState.isLoading
                              ? 'Checking your scheduled sessions'
                              : eventsState.hasError
                              ? 'Tap to retry in Study Planner'
                              : 'Create a plan to start revising',
                        )
                      else
                        ContinueActivityCard(
                          title: plan.documentTitle,
                          subtitle: plan.mode.label,
                          progress: progress.fraction,
                          onTap: next == null || !next.contentReady
                              ? null
                              : () => context.pushNamed(
                                  'studySession',
                                  pathParameters: {
                                    'planId': next.planId,
                                    'sessionId': next.sessionId ?? next.id,
                                  },
                                ),
                        ),
                      const SizedBox(height: 36),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
