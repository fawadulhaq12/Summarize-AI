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
        title: Text('Study Planner', style: AppTypography.titleMedium.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
        centerTitle: true,
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: (ModalRoute.of(context)?.canPop ?? false)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                tooltip: 'Back',
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    try {
                      if (context.canPop()) {
                        context.pop();
                      }
                    } catch (_) {}
                  }
                },
              )
            : null,
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded, color: Colors.white),
            tooltip: 'Review History',
            onPressed: () {
              // TODO: Navigate to history
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Header section
          Container(
            color: AppColors.primaryDark,
            padding: const EdgeInsets.only(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              bottom: AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Upload your material and schedule smart revision.',
                  style: AppTypography.bodyMedium.copyWith(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
                ElevatedButton.icon(
                  onPressed: () => context.pushNamed(RouteNames.studyPlanSetup),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.primaryDark,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    'Create Study Plan',
                    style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700, color: AppColors.primaryDark),
                  ),
                ),
              ],
            ),
          ),
          
          Expanded(
            child: eventsAsync.when(
              loading: () => const Center(child: AppLoading(message: 'Loading schedule...')),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (allEvents) {
                final selected = calendarState.selectedDate;

                final dayEvents = allEvents.where((e) {
                  final dt = e.scheduledDateTime;
                  return dt.year == selected.year && dt.month == selected.month && dt.day == selected.day;
                }).toList();

                return Column(
                  children: [
                    // Calendar Strip
                    Container(
                      color: AppColors.surface,
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                            child: Row(
                              children: [
                                Text(
                                  _getMonthYear(selected),
                                  style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          SizedBox(
                            height: 72,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                              itemCount: 30, // Simplified month view logic for now
                              itemBuilder: (context, index) {
                                final now = DateTime.now();
                                final day = DateTime(now.year, now.month, 1).add(Duration(days: index));

                                final isSelected = day.year == selected.year &&
                                    day.month == selected.month &&
                                    day.day == selected.day;

                                final hasEvents = allEvents.any((e) =>
                                    e.scheduledDateTime.year == day.year &&
                                    e.scheduledDateTime.month == day.month &&
                                    e.scheduledDateTime.day == day.day);

                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                                  child: InkWell(
                                    onTap: () => notifier.selectDate(day),
                                    borderRadius: AppSpacing.roundedMd,
                                    child: Container(
                                      width: 52,
                                      decoration: BoxDecoration(
                                        color: isSelected ? AppColors.primary : AppColors.background,
                                        borderRadius: AppSpacing.roundedMd,
                                        border: Border.all(
                                          color: isSelected ? AppColors.primary : AppColors.border,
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
                                              color: isSelected ? Colors.white70 : AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${day.day}',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: isSelected ? Colors.white : AppColors.textPrimary,
                                            ),
                                          ),
                                          if (hasEvents) ...[
                                            const SizedBox(height: 3),
                                            Container(
                                              width: 5,
                                              height: 5,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: isSelected ? Colors.white : AppColors.primary,
                                              ),
                                            ),
                                          ] else
                                            const SizedBox(height: 8),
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
                    const Divider(height: 1),
                    
                    // Sessions List
                    Expanded(
                      child: dayEvents.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.event_available_rounded, size: 48, color: AppColors.textTertiary),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    'No study plans yet.',
                                    style: AppTypography.titleSmall.copyWith(color: AppColors.textPrimary),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Upload your study material and create your first revision schedule.',
                                    style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              itemCount: dayEvents.length,
                              itemBuilder: (context, index) {
                                return _SessionCard(event: dayEvents[index]);
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _getMonthYear(DateTime date) {
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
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
    final timeStr = '${event.scheduledDateTime.hour.toString().padLeft(2, '0')}:${event.scheduledDateTime.minute.toString().padLeft(2, '0')}';
    final endTime = event.scheduledDateTime.add(Duration(minutes: event.durationMinutes));
    final endTimeStr = '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';
    final isCompleted = event.status == ReviewSessionStatus.completed;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Text(
                  '$timeStr–$endTimeStr',
                  style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                ),
                if (isCompleted) ...[
                  const SizedBox(height: 4),
                  const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 16),
                ],
                if (event.status == ReviewSessionStatus.scheduled) ...[
                  const SizedBox(height: 4),
                  Text('Scheduled', style: AppTypography.labelSmall.copyWith(color: AppColors.primary)),
                ],
              ],
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.documentTitle,
                    style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${event.mode.label} • ${event.durationMinutes} min',
                    style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: AppColors.textSecondary),
              onSelected: (value) {
                // Handle manage actions
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'view',
                  child: Text('View details'),
                ),
                const PopupMenuItem<String>(
                  value: 'edit',
                  child: Text('Edit schedule'),
                ),
                const PopupMenuItem<String>(
                  value: 'pause',
                  child: Text('Pause'),
                ),
                const PopupMenuItem<String>(
                  value: 'delete',
                  child: Text('Delete', style: TextStyle(color: AppColors.error)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
