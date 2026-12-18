import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';

class StudyActivityCard extends StatelessWidget {
  const StudyActivityCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Study Activity',
                style: AppTypography.of(context).titleMedium!.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.of(context).textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.of(context).primaryLight,
                  borderRadius: AppSpacing.roundedSm,
                ),
                child: Text(
                  'This Week',
                  style: AppTypography.of(context).labelSmall!.copyWith(
                    color: AppColors.of(context).primaryAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          // Bar Chart Simulation
          SizedBox(
            height: 140,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: const [
                _ActivityBar(day: 'Mon', fraction: 0.45, hours: '1.5h'),
                _ActivityBar(day: 'Tue', fraction: 0.65, hours: '2.4h'),
                _ActivityBar(
                  day: 'Wed',
                  fraction: 0.85,
                  hours: '3.1h',
                  isHighlight: true,
                ),
                _ActivityBar(day: 'Thu', fraction: 0.35, hours: '1.2h'),
                _ActivityBar(
                  day: 'Fri',
                  fraction: 0.90,
                  hours: '3.5h',
                  isHighlight: true,
                ),
                _ActivityBar(day: 'Sat', fraction: 0.50, hours: '1.8h'),
                _ActivityBar(day: 'Sun', fraction: 0.70, hours: '2.5h'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityBar extends StatelessWidget {
  final String day;
  final double fraction;
  final String hours;
  final bool isHighlight;

  const _ActivityBar({
    required this.day,
    required this.fraction,
    required this.hours,
    this.isHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          hours,
          style: AppTypography.of(context).labelSmall!.copyWith(
            fontSize: 10,
            color: isHighlight
                ? AppColors.of(context).primaryAccent
                : AppColors.of(context).textTertiary,
            fontWeight: isHighlight ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 22,
          height: 90 * fraction,
          decoration: BoxDecoration(
            color: isHighlight
                ? AppColors.primary
                : AppColors.of(context).tintedSurface(const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(6),
            gradient: isHighlight ? AppColors.primaryGradient : null,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          day,
          style: AppTypography.of(context).labelSmall!.copyWith(
            fontWeight: FontWeight.w600,
            color: isHighlight
                ? AppColors.of(context).primaryDarkAccent
                : AppColors.of(context).textSecondary,
          ),
        ),
      ],
    );
  }
}

class SubjectDistributionCard extends StatelessWidget {
  const SubjectDistributionCard({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subject Distribution',
            style: AppTypography.of(context).titleMedium!.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.of(context).textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _SubjectProgress(
            name: 'Machine Learning',
            percent: 45,
            color: AppColors.primary,
          ),
          const SizedBox(height: AppSpacing.sm),
          _SubjectProgress(
            name: 'Biology Chapter 5',
            percent: 30,
            color: const Color(0xFF0284C7),
          ),
          const SizedBox(height: AppSpacing.sm),
          _SubjectProgress(
            name: 'AI Research & Integrity',
            percent: 25,
            color: const Color(0xFFF59E0B),
          ),
        ],
      ),
    );
  }
}

class _SubjectProgress extends StatelessWidget {
  final String name;
  final int percent;
  final Color color;

  const _SubjectProgress({
    required this.name,
    required this.percent,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                name,
                style: AppTypography.of(
                  context,
                ).titleSmall!.copyWith(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              '$percent%',
              style: AppTypography.of(
                context,
              ).labelSmall!.copyWith(fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percent / 100,
            backgroundColor: AppColors.of(
              context,
            ).tintedSurface(const Color(0xFFF1F5F9)),
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 8,
          ),
        ),
      ],
    );
  }
}
