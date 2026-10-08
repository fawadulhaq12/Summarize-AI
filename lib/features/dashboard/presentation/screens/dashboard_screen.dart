import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../navigation/presentation/widgets/app_drawer.dart';
import '../providers/dashboard_provider.dart';
import '../widgets/continue_activity_card.dart';
import '../widgets/dashboard_header.dart';
import '../widgets/learning_hero_card.dart';
import '../widgets/primary_feature_card.dart';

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
    final dashboardAsync = ref.watch(dashboardDataProvider);
    final isMobile = context.isMobile;

    return AppScaffold(
      drawer: isMobile ? const AppDrawer() : null,
      body: dashboardAsync.when(
        loading: () =>
            const AppLoading(message: 'Loading your learning overview...'),
        error: (err, stack) => AppErrorView(
          message: err.toString(),
          onRetry: () => ref.read(dashboardDataProvider.notifier).refresh(),
        ),
        data: (data) {
          return RefreshIndicator(
            color: AppColors.primaryDark,
            onRefresh: () => ref.read(dashboardDataProvider.notifier).refresh(),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 14,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Header (Greeting, Streak, Notifications, Profile)
                      DashboardHeader(
                        userName: data.userName,
                        avatarUrl: data.avatarUrl,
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
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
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
                              accentColor: AppColors.primaryDark,
                              onTap: () =>
                                  context.pushNamed(RouteNames.summarize),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: PrimaryFeatureCard(
                              title: 'Study Planner',
                              icon: Icons.calendar_month_rounded,
                              accentColor: AppColors.primaryDark,
                              onTap: () => context.pushNamed(
                                RouteNames.revisionCalendar,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: PrimaryFeatureCard(
                              title: 'Task Manager',
                              icon: Icons.checklist_rounded,
                              accentColor: AppColors.primaryDark,
                              onTap: () => context.pushNamed(RouteNames.tasks),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      // 5. Lightweight Secondary Area: Continue Studying
                      const ContinueActivityCard(),
                      const SizedBox(height: AppSpacing.xl),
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
