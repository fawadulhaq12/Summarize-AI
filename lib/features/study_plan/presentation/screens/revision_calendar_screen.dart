import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/api_study_plan_repository.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/services/study_reminders.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../providers/study_plan_provider.dart';

class RevisionCalendarScreen extends ConsumerStatefulWidget {
  const RevisionCalendarScreen({super.key});

  @override
  ConsumerState<RevisionCalendarScreen> createState() =>
      _RevisionCalendarScreenState();
}

class _RevisionCalendarScreenState extends ConsumerState<RevisionCalendarScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final currentSelected = ref
          .read(calendarViewNotifierProvider)
          .selectedDate;
      if (currentSelected.year != today.year ||
          currentSelected.month != today.month ||
          currentSelected.day != today.day) {
        ref.read(calendarViewNotifierProvider.notifier).selectDate(today);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final events = ref.read(calendarEventsProvider);
    if (!events.isLoading &&
        events.hasError &&
        events.error is! StudyPlanAuthException) {
      ref.invalidate(calendarEventsProvider);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
                  style: AppTypography.of(
                    context,
                  ).bodyMedium!.copyWith(color: colors.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                ElevatedButton.icon(
                  onPressed: () => context.pushNamed(RouteNames.studyPlanSetup),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: Icon(Icons.add_rounded, color: colors.onPrimary),
                  label: Text(
                    'Create Study Plan',
                    style: AppTypography.of(context).titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: eventsAsync.when(
              skipLoadingOnRefresh: false,
              loading: () => const Center(
                child: AppLoading(message: 'Loading schedule...'),
              ),
              error: (error, _) {
                final needsSignIn = error is StudyPlanAuthException;
                return AppErrorView(
                  title: needsSignIn
                      ? 'Sign in to Study Planner'
                      : 'Study Planner unavailable',
                  message: needsSignIn
                      ? 'Your session has expired. Sign in again to see your study plans.'
                      : error is StudyPlanRequestException
                      ? error.message
                      : 'We couldn’t load your study plans. Please try again.',
                  retryLabel: needsSignIn ? 'Sign In' : 'Retry',
                  onRetry: needsSignIn
                      ? _signInAgain
                      : () => ref.invalidate(calendarEventsProvider),
                );
              },
              data: (allEvents) {
                final selected = calendarState.selectedDate;

                final dayEvents = allEvents.where((e) {
                  final dt = e.scheduledDateTime;
                  return dt.year == selected.year &&
                      dt.month == selected.month &&
                      dt.day == selected.day;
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
                                  Icon(
                                    Icons.event_available_rounded,
                                    size: 48,
                                    color: colors.onSurfaceVariant,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  Text(
                                    allEvents.isEmpty
                                        ? 'No study plans yet.'
                                        : 'No study sessions for this day.',
                                    style: AppTypography.of(context).titleSmall!
                                        .copyWith(color: colors.onSurface),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    allEvents.isEmpty
                                        ? 'Upload your study material and create your first revision schedule.'
                                        : 'Select another date to view scheduled sessions.',
                                    style: AppTypography.of(context).bodySmall!
                                        .copyWith(
                                          color: colors.onSurfaceVariant,
                                        ),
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

  Future<void> _signInAgain() async {
    try {
      await ref.read(authNotifierProvider.notifier).signOut();
      if (mounted) context.goNamed(RouteNames.login);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not reopen sign-in. Please try again.'),
          ),
        );
      }
    }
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = widget.selectedDate;
    final monthDate = DateTime(selected.year, selected.month);
    final daysInMonth = DateUtils.getDaysInMonth(
      monthDate.year,
      monthDate.month,
    );

    return Container(
      color: colors.surface,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Row(
              children: [
                Text(
                  _getMonthYear(selected),
                  style: AppTypography.of(
                    context,
                  ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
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
                final day = DateTime(
                  monthDate.year,
                  monthDate.month,
                  index + 1,
                );

                final isSelected =
                    day.year == selected.year &&
                    day.month == selected.month &&
                    day.day == selected.day;

                final hasEvents = widget.allEvents.any(
                  (e) =>
                      e.scheduledDateTime.year == day.year &&
                      e.scheduledDateTime.month == day.month &&
                      e.scheduledDateTime.day == day.day,
                );

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _itemMargin),
                  child: InkWell(
                    key: ValueKey('date_card_${day.day}'),
                    onTap: () => _onDateTapped(day),
                    borderRadius: AppSpacing.roundedMd,
                    child: Container(
                      width: _itemWidth,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? colors.primary
                            : Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: AppSpacing.roundedMd,
                        border: Border.all(
                          color: isSelected
                              ? colors.primary
                              : colors.outlineVariant,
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
                                  ? colors.onPrimary.withValues(alpha: 0.7)
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${day.day}',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: isSelected
                                  ? colors.onPrimary
                                  : colors.onSurface,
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
                                    ? colors.onPrimary
                                    : colors.primary,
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

class _SessionCard extends ConsumerWidget {
  final ReviewEventModel event;

  const _SessionCard({required this.event});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final timeStr =
        '${event.scheduledDateTime.hour.toString().padLeft(2, '0')}:${event.scheduledDateTime.minute.toString().padLeft(2, '0')}';
    final endTime = event.scheduledDateTime.add(
      Duration(minutes: event.durationMinutes),
    );
    final endTimeStr =
        '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';
    final isCompleted = event.status == ReviewSessionStatus.completed;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        backgroundColor: colors.surface,
        borderColor: colors.outlineVariant,
        onTap: event.sessionId == null ? null : () => _open(context),
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Text(
                  '$timeStr–$endTimeStr',
                  style: AppTypography.of(context).titleSmall!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
                if (isCompleted) ...[
                  const SizedBox(height: 4),
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.strongAccent(colors),
                    size: 16,
                  ),
                ],
                if (!isCompleted) ...[
                  const SizedBox(height: 4),
                  Text(
                    event.status.label,
                    style: AppTypography.of(
                      context,
                    ).labelSmall!.copyWith(color: colors.primary),
                  ),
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
                    style: AppTypography.of(context).titleSmall!.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${event.mode.label} • ${event.durationMinutes} min',
                    style: AppTypography.of(
                      context,
                    ).bodySmall!.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(
                Icons.more_vert_rounded,
                color: colors.onSurfaceVariant,
              ),
              onSelected: (value) => _manage(context, ref, value),
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'view',
                  child: Text('View details'),
                ),
                const PopupMenuItem<String>(
                  value: 'edit',
                  child: Text('Edit schedule'),
                ),
                PopupMenuItem<String>(
                  value: 'pause',
                  child: Text(
                    event.planStatus == 'paused' ? 'Resume' : 'Pause',
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Text('Delete', style: TextStyle(color: colors.error)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _open(BuildContext context) => context.pushNamed(
    'studySession',
    pathParameters: {
      'planId': event.planId,
      'sessionId': event.sessionId ?? event.id,
    },
  );

  Future<void> _manage(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    if (action == 'view') {
      _open(context);
      return;
    }
    if (action == 'edit') {
      context.pushNamed(
        RouteNames.studyPlanSetup,
        queryParameters: {'planId': event.planId, 'step': '1'},
      );
      return;
    }
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Delete Study Plan?'),
          content: const Text(
            'Future reminders will be cancelled. Recorded progress is retained.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    try {
      final status = action == 'delete'
          ? 'deleted'
          : event.planStatus == 'paused'
          ? 'active'
          : 'paused';
      try {
        await ref.read(studyPlanApiProvider).setStatus(event.planId, status);
      } on StudyPlanRequestException catch (error) {
        if (status != 'active' ||
            !error.message.contains('Confirm the remaining schedule')) {
          rethrow;
        }
        if (!context.mounted) return;
        final choice = await showDialog<String>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('Resume remaining sessions?'),
            content: Text(error.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, 'edit'),
                child: const Text('Edit schedule'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, 'resume'),
                child: const Text('Resume'),
              ),
            ],
          ),
        );
        if (!context.mounted || choice == null) return;
        if (choice == 'edit') {
          context.pushNamed(
            RouteNames.studyPlanSetup,
            queryParameters: {'planId': event.planId, 'step': '1'},
          );
          return;
        }
        await ref
            .read(studyPlanApiProvider)
            .setStatus(event.planId, status, confirmRemaining: true);
      }
      if (!context.mounted) return;
      ref.invalidate(calendarEventsProvider);
      final enabled = ref.read(notificationPreferenceProvider);
      try {
        await StudyReminders.reconcile(
          await ref.read(calendarEventsProvider.future),
          enabled: enabled,
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Plan changed. Android reminders could not be updated. Reopen the app to retry.',
              ),
            ),
          );
        }
      }
    } catch (error) {
      if (context.mounted) {
        if (action == 'pause' &&
            event.planStatus == 'paused' &&
            error.toString().contains('no future sessions')) {
          final revise = await showDialog<bool>(
            context: context,
            builder: (dialog) => AlertDialog(
              title: const Text('Revise study schedule?'),
              content: const Text(
                'No future sessions remain in this study period. Choose a revised schedule, then resume the plan.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  child: const Text('Edit schedule'),
                ),
              ],
            ),
          );
          if (revise == true && context.mounted) {
            context.pushNamed(
              RouteNames.studyPlanSetup,
              queryParameters: {'planId': event.planId, 'step': '1'},
            );
          }
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }
}
