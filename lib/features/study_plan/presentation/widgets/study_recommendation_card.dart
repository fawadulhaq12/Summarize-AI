import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/models/study_recommendation.dart';

class StudyRecommendationCard extends StatelessWidget {
  const StudyRecommendationCard({
    super.key,
    required this.recommendation,
    required this.loading,
    required this.applied,
    required this.onApply,
  });

  final StudyRecommendation? recommendation;
  final bool loading;
  final bool applied;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final result = recommendation;
    final schedule = loading ? null : result?.schedule;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = dark ? AppColors.darkPrimary : AppColors.primaryDark;
    final textColor = dark
        ? AppColors.darkTextPrimary
        : AppColors.of(context).textPrimary;
    final secondary = AppTypography.of(context).bodySmall!.copyWith(
      color: dark
          ? AppColors.darkTextSecondary
          : AppColors.of(context).textSecondary,
    );
    final label = AppTypography.of(
      context,
    ).labelSmall!.copyWith(color: secondary.color);
    final value = AppTypography.of(
      context,
    ).labelMedium!.copyWith(color: textColor);
    final localizations = MaterialLocalizations.of(context);

    return AppCard(
      backgroundColor: dark
          ? AppColors.darkSurface
          : AppColors.of(context).surface,
      borderColor: dark ? AppColors.darkBorder : AppColors.of(context).border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: dark
                      ? AppColors.darkPrimaryLight
                      : AppColors.of(
                          context,
                        ).primaryLight.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recommended Study Plan',
                      style: AppTypography.of(
                        context,
                      ).titleSmall!.copyWith(color: textColor),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      loading
                          ? 'Analyzing your material…'
                          : schedule == null
                          ? 'No suggested schedule. You can set your own study period.'
                          : 'Suggested schedule for your study material.',
                      style: secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (schedule != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              schedule.duration == 1 ? '1 day' : '${schedule.duration} days',
              style: AppTypography.of(context).titleMedium!.copyWith(
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            Text(_dateRange(localizations, schedule), style: secondary),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = AppSpacing.sm;
                final cellWidth = (constraints.maxWidth - gap) / 2;
                final scaledMinimum =
                    MediaQuery.textScalerOf(context).scale(12.5) * 8;
                final width = cellWidth < scaledMinimum
                    ? constraints.maxWidth
                    : cellWidth;
                final metrics = [
                  (
                    'Time window',
                    '${_time(context, schedule.from)} – ${_time(context, schedule.to)}',
                  ),
                  ('Interval', '${schedule.interval} min'),
                  (
                    'Maximum per day',
                    localizations.formatDecimal(schedule.maximum),
                  ),
                  (
                    'Feasible sessions',
                    localizations.formatDecimal(schedule.sessions),
                  ),
                ];
                return Wrap(
                  spacing: gap,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final (heading, detail) in metrics)
                      SizedBox(
                        width: width,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(heading, style: label),
                            Text(detail, style: value),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
          if (!loading && result != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xxs,
              children: [
                Text(
                  '${localizations.formatDecimal(result.wordCount)} extracted words',
                  style: secondary,
                ),
                if (result.topicCount case final count?)
                  Text(
                    count == 1
                        ? '1 topic'
                        : '${localizations.formatDecimal(count)} topics',
                    style: secondary,
                  ),
                if (result.complexity case final complexity?)
                  Text(
                    'Estimated ${complexity.toLowerCase()} complexity',
                    style: secondary,
                  ),
              ],
            ),
            ExpansionTile(
              key: ValueKey((result.sourceId, result.contentType)),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: AppSpacing.sm),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              expandedAlignment: AlignmentDirectional.centerStart.resolve(
                Directionality.of(context),
              ),
              minTileHeight: 44,
              shape: const Border(),
              collapsedShape: const Border(),
              iconColor: accent,
              collapsedIconColor: accent,
              title: Text('Why this recommendation?', style: value),
              children: [
                if (schedule != null) ...[
                  Text(
                    '${schedule.quantity} ${schedule.quantity == 1 ? 'learning item' : 'learning items'} per session',
                    style: value,
                  ),
                  Text(_weekdays(schedule.weekdays), style: secondary),
                  Text(
                    'The daily maximum is an upper limit. The session total reflects the times that fit.',
                    style: secondary,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                Text(result.explanation, style: secondary),
                for (final assumption in result.assumptions)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Text(assumption, style: secondary),
                  ),
              ],
            ),
          ] else ...[
            const SizedBox(height: AppSpacing.sm),
          ],
          AppButton(
            label: applied && schedule != null ? 'Applied' : 'Use Recommended',
            variant: applied && schedule != null
                ? AppButtonVariant.secondary
                : AppButtonVariant.primary,
            onPressed: schedule == null ? null : onApply,
          ),
        ],
      ),
    );
  }

  String _dateRange(
    MaterialLocalizations dates,
    RecommendedStudySchedule schedule,
  ) {
    if (schedule.start == schedule.end) {
      return dates.formatShortMonthDay(schedule.start);
    }
    if (schedule.start.year != schedule.end.year) {
      return '${dates.formatShortDate(schedule.start)} – ${dates.formatShortDate(schedule.end)}';
    }
    return '${dates.formatShortMonthDay(schedule.start)} – ${dates.formatShortMonthDay(schedule.end)}';
  }

  String _time(BuildContext context, int minutes) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  String _weekdays(Set<int> weekdays) {
    if (weekdays.length == 7) return 'Study days: Any day';
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final ordered = weekdays.toList()..sort();
    return 'Study days: ${ordered.map((day) => names[day - 1]).join(', ')}';
  }
}
