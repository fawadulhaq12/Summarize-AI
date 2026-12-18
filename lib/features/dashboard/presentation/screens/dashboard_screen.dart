import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/continue_activity_card.dart';
import '../widgets/dashboard_header.dart';
import '../widgets/learning_hero_card.dart';
import '../widgets/primary_feature_card.dart';
import '../../../study_plan/presentation/providers/study_plan_provider.dart';
import '../../../study_plan/domain/models/review_event_model.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

/// Summarize AI Home Dashboard
///
/// Refined with botanical sage, olive and cream design language:
/// 1. Elegant Header (Greeting, Streak, Notifications, Avatar)
/// 2. Large Learning Hero Card ("Learn Smarter. Achieve More.")
/// 3. Quick Actions (Summary, Study Planner, Task Manager — ALWAYS HORIZONTAL)
/// 4. Minimalist Continue Activity Card
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final dashboardAsync = ref.watch(dashboardDataProvider);
    final user = ref.watch(authNotifierProvider).valueOrNull;
    final eventsState = ref.watch(calendarEventsProvider);
    final events = eventsState.valueOrNull ?? const <ReviewEventModel>[];
    final active = events.where((event) => event.planStatus == 'active' && event.status != ReviewSessionStatus.completed).toList()
      ..sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    final next = active.firstOrNull;
    final planEvents = next == null ? const <ReviewEventModel>[] : events.where((event) => event.planId == next.planId).toList();
    final progress = planEvents.isEmpty ? 0.0 : planEvents.where((event) => event.status == ReviewSessionStatus.completed).length / planEvents.length;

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
            onRefresh: () => ref.read(dashboardDataProvider.notifier).refresh(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Header (Top Actions: Notifications, Profile; Greeting & Streak)
                      DashboardHeader(
                        userName: data.userName,
                        avatarUrl: user?.avatarUrl ?? '',
                        streakDays: _studyStreak(events, DateTime.now()),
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
                      Row(
                        children: [
                          Expanded(
                            child: PrimaryFeatureCard(
                              title: 'Summary',
                              icon: Icons.auto_stories_rounded,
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
                              icon: Icons.checklist_rounded,
                              onTap: () => context.goNamed(RouteNames.tasks),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      // 5. Lightweight Secondary Area: Continue Studying
                      if (next == null)
                        ContinueActivityCard(
                          title: eventsState.isLoading ? 'Loading study plans…' : eventsState.hasError ? 'Study plans unavailable' : 'No study plan yet',
                          subtitle: eventsState.isLoading ? 'Checking your scheduled sessions' : eventsState.hasError ? 'Tap to retry in Study Planner' : 'Create a plan to start revising',
                        )
                      else
                        ContinueActivityCard(title: next.documentTitle, subtitle: next.mode.label,
                          progress: progress, onTap: () => context.goNamed(RouteNames.study)),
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

  int _studyStreak(List<ReviewEventModel> events, DateTime now) {
    DateTime day(DateTime value) => DateTime.utc(value.year, value.month, value.day);
    final completed = events.where((event) => event.status == ReviewSessionStatus.completed)
      .map((event) => day(event.scheduledDateTime.toLocal())).toSet();
    var cursor = day(now);
    if (!completed.contains(cursor)) cursor = cursor.subtract(const Duration(days: 1));
    var streak = 0;
    while (completed.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}
