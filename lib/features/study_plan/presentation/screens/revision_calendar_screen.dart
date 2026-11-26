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
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/review_event_model.dart';
import '../providers/study_plan_provider.dart';

class RevisionCalendarScreen extends ConsumerStatefulWidget {
  const RevisionCalendarScreen({super.key});

  @override
  ConsumerState<RevisionCalendarScreen> createState() => _RevisionCalendarScreenState();
}

class _RevisionCalendarScreenState extends ConsumerState<RevisionCalendarScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final currentSelected = ref.read(calendarViewNotifierProvider).selectedDate;
      if (currentSelected.year != today.year ||
          currentSelected.month != today.month ||
          currentSelected.day != today.day) {
        ref.read(calendarViewNotifierProvider.notifier).selectDate(today);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final calendarState = ref.watch(calendarViewNotifierProvider);
    final notifier = ref.read(calendarViewNotifierProvider.notifier);
    final eventsAsync = ref.watch(calendarEventsProvider);

    return AppScaffold(
      appBar: const AppTransparentAppBar(
        title: 'Study Planner',
        fallbackRouteName: RouteNames.home,
      ),
      body: Column(
        children: [
          // Header section
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Upload your material and schedule smart revision.',
                  style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                ElevatedButton.icon(
                  onPressed: () => context.pushNamed(RouteNames.studyPlanSetup),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.add_rounded, color: Colors.white),
                  label: Text(
                    'Create Study Plan',
                    style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700, color: Colors.white),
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
                    _HorizontalDateStrip(
                      selectedDate: selected,
                      allEvents: allEvents,
                      onDateSelected: (date) => notifier.selectDate(date),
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
}

class _HorizontalDateStrip extends StatefulWidget {
  final DateTime selectedDate;
  final List<ReviewEventModel> allEvents;
  final ValueChanged<DateTime> onDateSelected;

  const _HorizontalDateStrip({
    required this.selectedDate,
    required this.allEvents,
    required this.onDateSelected,
  });

  @override
  State<_HorizontalDateStrip> createState() => _HorizontalDateStripState();
}

class _HorizontalDateStripState extends State<_HorizontalDateStrip> {
  late final ScrollController _scrollController;
  DateTime? _lastTappedDate;

  static const double _itemWidth = 52.0;
  static const double _itemMargin = 4.0;
  static const double _itemSlotWidth = _itemWidth + (_itemMargin * 2); // 60.0
  static const double _listPadding = AppSpacing.md; // 16.0

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToDate(widget.selectedDate, animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant _HorizontalDateStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDate.year != widget.selectedDate.year ||
        oldWidget.selectedDate.month != widget.selectedDate.month ||
        oldWidget.selectedDate.day != widget.selectedDate.day) {
      if (_lastTappedDate == null ||
          _lastTappedDate!.year != widget.selectedDate.year ||
          _lastTappedDate!.month != widget.selectedDate.month ||
          _lastTappedDate!.day != widget.selectedDate.day) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollToDate(widget.selectedDate, animate: true);
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToDate(DateTime date, {bool animate = false}) {
    if (!mounted || !_scrollController.hasClients) return;

    final dayIndex = date.day - 1;
    final cardLeft = _listPadding + (dayIndex * _itemSlotWidth) + _itemMargin;
    final cardCenter = cardLeft + (_itemWidth / 2);

    final position = _scrollController.position;
    final viewportDimension = position.viewportDimension;
    final targetOffset = cardCenter - (viewportDimension / 2);

    final minOffset = position.minScrollExtent;
    final maxOffset = position.maxScrollExtent;
    final clampedOffset = targetOffset.clamp(minOffset, maxOffset);

    if (animate) {
      _scrollController.animateTo(
        clampedOffset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    } else {
      _scrollController.jumpTo(clampedOffset);
    }
  }

  void _onDateTapped(DateTime day) {
    _lastTappedDate = day;
    widget.onDateSelected(day);
    _scrollToDate(day, animate: true);
  }

  String _getMonthYear(DateTime date) {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  String _getDayAbbreviation(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selectedDate;
    final monthDate = DateTime(selected.year, selected.month);
    final daysInMonth = DateUtils.getDaysInMonth(monthDate.year, monthDate.month);

    return Container(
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
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: _listPadding),
              itemCount: daysInMonth,
              itemExtent: _itemSlotWidth,
              itemBuilder: (context, index) {
                final day = DateTime(monthDate.year, monthDate.month, index + 1);

                final isSelected = day.year == selected.year &&
                    day.month == selected.month &&
                    day.day == selected.day;

                final hasEvents = widget.allEvents.any((e) =>
                    e.scheduledDateTime.year == day.year &&
                    e.scheduledDateTime.month == day.month &&
                    e.scheduledDateTime.day == day.day);

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _itemMargin),
                  child: InkWell(
                    key: ValueKey('date_card_${day.day}'),
                    onTap: () => _onDateTapped(day),
                    borderRadius: AppSpacing.roundedMd,
                    child: Container(
                      width: _itemWidth,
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
    );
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
