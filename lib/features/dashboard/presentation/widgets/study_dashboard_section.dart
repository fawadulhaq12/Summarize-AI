import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/entities/dashboard_entities.dart';
import 'overview_cards.dart';
import 'recent_documents.dart';
import 'recent_summaries_section.dart';
import 'upcoming_sessions.dart';

class StudyDashboardSection extends StatelessWidget {
  final DashboardData data;

  const StudyDashboardSection({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Recent Summaries Feed
        const RecentSummariesSection(),
        const SizedBox(height: AppSpacing.lg),

        // 2. Study Shortcuts
        Text(
          'Active Recall & Practice',
          style: AppTypography.of(context).titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.of(context).textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _StudyShortcutCard(
                title: 'Practice MCQs',
                subtitle: 'Test comprehension',
                icon: LearningCategoryIcons.quiz,
                color: const Color(0xFF8B5CF6),
                bgColor: const Color(0xFFF5F3FF),
                onTap: () {
                  context.pushNamed(
                    RouteNames.mcqGenerator,
                    pathParameters: {'id': 'doc-1'},
                  );
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StudyShortcutCard(
                title: 'Flashcards',
                subtitle: 'Spaced repetition',
                icon: Icons.psychology_rounded,
                color: const Color(0xFF10B981),
                bgColor: const Color(0xFFD1FAE5),
                onTap: () {
                  context.pushNamed(
                    RouteNames.flashcards,
                    pathParameters: {'id': 'doc-1'},
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _StudyShortcutCard(
                title: 'Study Planner',
                subtitle: 'Paced schedule',
                icon: Icons.calendar_month_rounded,
                color: const Color(0xFFD97706),
                bgColor: const Color(0xFFFEF3C7),
                onTap: () {
                  context.pushNamed(
                    RouteNames.studyPlanSetup,
                    pathParameters: {'id': 'doc-1'},
                  );
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _StudyShortcutCard(
                title: 'Revision Plan',
                subtitle: 'Upcoming dates',
                icon: Icons.alarm_rounded,
                color: const Color(0xFF4355F5),
                bgColor: const Color(0xFFEEF2FF),
                onTap: () {
                  context.pushNamed(RouteNames.revisionCalendar);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),

        // 3. Learning Progress Overview
        OverviewCards(metrics: data.overviewMetrics),
        const SizedBox(height: AppSpacing.lg),

        // 4. Recent Documents
        RecentDocuments(documents: data.recentDocuments),
        const SizedBox(height: AppSpacing.lg),

        // 5. Upcoming Sessions
        UpcomingSessions(sessions: data.upcomingSessions),
      ],
    );
  }
}

class _StudyShortcutCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final VoidCallback onTap;

  const _StudyShortcutCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.roundedMd,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: AppColors.of(context).border),
            boxShadow: AppSpacing.subtleShadow,
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: AppSpacing.roundedSm,
                ),
                child: switch (LearningCategory.forIcon(icon)) {
                  final category? => LearningCategoryIcon(category, size: 38),
                  null => Icon(icon, color: color, size: 20),
                },
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.of(context).titleSmall!.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: AppTypography.of(context).bodySmall!.copyWith(
                        color: AppColors.of(context).textSecondary,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
