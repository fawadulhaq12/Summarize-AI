import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../tasks/presentation/providers/tasks_provider.dart';
import '../../domain/entities/dashboard_entities.dart';

class OverviewCards extends StatelessWidget {
  final List<OverviewMetricItem> metrics;

  const OverviewCards({super.key, required this.metrics});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              "Today's Overview",
              style: AppTypography.of(context).titleMedium!.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.of(context).textPrimary,
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: AppColors.of(context).textTertiary,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: metrics.map((metric) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: _MetricCard(metric: metric),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _MetricCard extends ConsumerWidget {
  final OverviewMetricItem metric;

  const _MetricCard({required this.metric});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTasks = metric.id == 'om_tasks';
    final value = isTasks
        ? ref.watch(
            tasksNotifierProvider.select(
              (state) =>
                  state.hasLoaded ? state.pendingToday.length.toString() : '—',
            ),
          )
        : metric.value;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.of(context).surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(color: AppColors.of(context).border),
        boxShadow: AppSpacing.subtleShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(metric.icon, color: metric.accentColor, size: 16),
              const SizedBox(width: 4),
              Text(
                value,
                style: AppTypography.of(context).titleLarge!.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.of(context).textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            metric.title,
            style: AppTypography.of(context).labelSmall!.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.of(context).textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            isTasks ? 'Due' : metric.subtitle,
            style: AppTypography.of(context).labelSmall!.copyWith(
              fontSize: 9,
              color: AppColors.of(context).textTertiary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
