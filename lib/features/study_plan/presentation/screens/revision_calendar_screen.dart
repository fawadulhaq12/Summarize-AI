import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_plan_model.dart';
import '../providers/study_plan_provider.dart';

class RevisionCalendarScreen extends ConsumerWidget {
  const RevisionCalendarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calendarState = ref.watch(calendarViewNotifierProvider);
    final notifier = ref.read(calendarViewNotifierProvider.notifier);
    final eventsAsync = ref.watch(calendarEventsProvider);

    return AppScaffold(
      appBar: AppBar(
        title: const Text('Revision Calendar'),
        actions: [
          IconButton(
            icon: Icon(
              calendarState.isWeeklyView
                  ? Icons.calendar_view_month_rounded
                  : Icons.calendar_view_week_rounded,
            ),
            tooltip: calendarState.isWeeklyView
                ? 'Switch to Month'
                : 'Switch to Week',
            onPressed: () => notifier.toggleView(),
          ),
        ],
      ),
      body: eventsAsync.when(
        loading: () => const Center(
          child: AppLoading(message: 'Loading revision schedule...'),
        ),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (allEvents) {
          // Normalized selected day comparison
          final selected = calendarState.selectedDate;

          final dayEvents = allEvents.where((e) {
            final dt = e.scheduledDateTime;
            final isSameDay =
                dt.year == selected.year &&
                dt.month == selected.month &&
                dt.day == selected.day;

            if (calendarState.statusFilter != null) {
              return isSameDay && e.status == calendarState.statusFilter;
            }
            return isSameDay;
          }).toList();

          return Column(
            children: [
              // Top Calendar Strip / Week Selector
              Container(
                color: AppColors.surface,
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Column(
                  children: [
                    // Month / Year Label and View Mode Badge
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _getMonthYear(selected),
                              style: AppTypography.titleMedium.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: AppSpacing.roundedSm,
                            ),
                            child: Text(
                              calendarState.isWeeklyView
                                  ? 'Week View'
                                  : 'Month View',
                              style: AppTypography.labelSmall.copyWith(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Day Strip
                    SizedBox(
                      height: 72,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        itemCount: calendarState.isWeeklyView ? 7 : 30,
                        itemBuilder: (context, index) {
                          final now = DateTime.now();
                          DateTime day;
                          if (calendarState.isWeeklyView) {
                            // Current week starting from Monday
                            final monday = now.subtract(
                              Duration(days: now.weekday - 1),
                            );
                            day = monday.add(Duration(days: index));
                          } else {
                            // Current month days
                            day = DateTime(
                              now.year,
                              now.month,
                              1,
                            ).add(Duration(days: index));
                          }

                          final isSelected =
                              day.year == selected.year &&
                              day.month == selected.month &&
                              day.day == selected.day;

                          final hasEvents = allEvents.any(
                            (e) =>
                                e.scheduledDateTime.year == day.year &&
                                e.scheduledDateTime.month == day.month &&
                                e.scheduledDateTime.day == day.day,
                          );

                          return Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4.0,
                            ),
                            child: InkWell(
                              onTap: () => notifier.selectDate(day),
                              borderRadius: AppSpacing.roundedMd,
                              child: Container(
                                width: 52,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.background,
                                  borderRadius: AppSpacing.roundedMd,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.border,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _getDayAbbreviation(day.weekday),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isSelected
                                            ? Colors.white70
                                            : AppColors.textTertiary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${day.day}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                    if (hasEvents) ...[
                                      const SizedBox(height: 3),
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.primary,
                                        ),
                                      ),
                                    ] else ...[
                                      const SizedBox(height: 8),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Filter Chips (All, Scheduled, Completed, Pending, Missed)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All Sessions'),
                        selected: calendarState.statusFilter == null,
                        onSelected: (_) => notifier.setStatusFilter(null),
                        selectedColor: AppColors.primaryLight,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      ...ReviewSessionStatus.values.map((status) {
                        final isSelected = calendarState.statusFilter == status;
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: FilterChip(
                            avatar: Icon(
                              status.icon,
                              size: 14,
                              color: status.color,
                            ),
                            label: Text(status.label),
                            selected: isSelected,
                            onSelected: (_) => notifier.setStatusFilter(
                              isSelected ? null : status,
                            ),
                            selectedColor: status.color.withValues(alpha: 0.15),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),

              const Divider(height: 1),

              // Day Sessions List
              Expanded(
                child: dayEvents.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.event_available_rounded,
                              size: 48,
                              color: AppColors.textTertiary,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              'No sessions scheduled for this date.',
                              style: AppTypography.titleSmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Tap any day with a dot indicator to view planned reviews.',
                              style: AppTypography.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: dayEvents.length,
                        itemBuilder: (context, index) {
                          final event = dayEvents[index];
                          return _SessionCard(event: event);
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _getMonthYear(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  String _getDayAbbreviation(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[weekday - 1];
  }
}

class _SessionCard extends StatelessWidget {
  final ReviewEventModel event;

  const _SessionCard({required this.event});

  @override
  Widget build(BuildContext context) {
    final timeStr =
        '${event.scheduledDateTime.hour.toString().padLeft(2, '0')}:${event.scheduledDateTime.minute.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Time badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: AppSpacing.roundedSm,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.access_time_rounded,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timeStr,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),

            // Event details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          event.documentTitle,
                          style: AppTypography.titleSmall.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: event.status.color.withValues(alpha: 0.12),
                          borderRadius: AppSpacing.roundedFull,
                          border: Border.all(
                            color: event.status.color.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              event.status.icon,
                              size: 12,
                              color: event.status.color,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              event.status.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: event.status.color,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        event.mode.icon,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${event.mode.label} • ${event.durationMinutes} min session',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // Action Launch button
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        if (event.mode == LearningMode.flashcards) {
                          context.pushNamed(
                            RouteNames.flashcards,
                            pathParameters: {'id': event.documentId},
                          );
                        } else {
                          context.pushNamed(
                            RouteNames.mcqGenerator,
                            pathParameters: {'id': event.documentId},
                          );
                        }
                      },
                      icon: const Icon(
                        Icons.play_circle_fill_rounded,
                        size: 18,
                      ),
                      label: Text(
                        event.status == ReviewSessionStatus.completed
                            ? 'Review Again'
                            : 'Start Session',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
