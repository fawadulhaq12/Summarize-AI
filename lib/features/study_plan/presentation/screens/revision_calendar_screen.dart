import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/learning_category_icon.dart';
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

class RevisionCalendarScreen extends StatelessWidget {
  const RevisionCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const ScaffoldMessenger(child: _RevisionCalendarView());
}

class _RevisionCalendarView extends ConsumerStatefulWidget {
  const _RevisionCalendarView();

  @override
  ConsumerState<_RevisionCalendarView> createState() =>
      _RevisionCalendarScreenState();
}

class _RevisionCalendarScreenState extends ConsumerState<_RevisionCalendarView>
    with WidgetsBindingObserver {
  String? _cachedOwner;
  List<ReviewEventModel>? _lastLoadedEvents;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ModalRoute.isCurrentOf(context) != false) {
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
    final owner = ref.watch(
      authNotifierProvider.select((state) => state.valueOrNull?.id),
    );
    if (_cachedOwner != owner) {
      _cachedOwner = owner;
      _lastLoadedEvents = null;
    }
    final eventsAsync = ref.watch(syncedStudyEventsProvider);
    if (eventsAsync is AsyncData<List<ReviewEventModel>> &&
        !eventsAsync.isLoading) {
      _lastLoadedEvents = eventsAsync.value;
    }
    ref.listen(syncedStudyEventsProvider, (_, next) {
      if (next.hasValue && !next.isLoading && !next.hasError) {
        ScaffoldMessenger.maybeOf(
          context,
        )?.resolveFeedback('study-schedule-refresh');
      }
      if (ModalRoute.isCurrentOf(context) != false &&
          !next.isLoading &&
          next.hasError &&
          next.error is! StudyPlanAuthException &&
          _lastLoadedEvents != null &&
          _cachedOwner == ref.read(authNotifierProvider).valueOrNull?.id) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.showFeedback(
          next.error is StudyPlanRequestException
              ? (next.error as StudyPlanRequestException).message
              : 'Couldn’t refresh the study schedule. Please try again.',
          tone: FeedbackTone.warning,
          title: 'Schedule couldn’t refresh',
          incident: 'study-schedule-refresh',
          persistent: true,
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => ref.invalidate(calendarEventsProvider),
          ),
        );
      }
    });
    final visibleEvents =
        eventsAsync.hasError &&
            eventsAsync.error is! StudyPlanAuthException &&
            _lastLoadedEvents != null
        ? AsyncData(_lastLoadedEvents!)
        : eventsAsync;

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
              horizontal: 18,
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
            child: visibleEvents.when(
              skipLoadingOnRefresh: true,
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
                          : _GroupedDayScheduleList(
                              dayEvents: dayEvents,
                              allEvents: allEvents,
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
        ScaffoldMessenger.of(context).showFeedback(
          'Could not reopen sign-in. Please try again.',
          tone: FeedbackTone.error,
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
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                _getMonthYear(selected),
                style: AppTypography.of(
                  context,
                ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height:
                72 +
                (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(0, 64) *
                    2,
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

class _PlanDayGroup {
  final String planId;
  final String documentTitle;
  final String revisionType;
  final String planStatus;
  final List<ReviewEventModel> sessions;
  final int planCompleted;
  final int planTotal;

  const _PlanDayGroup({
    required this.planId,
    required this.documentTitle,
    required this.revisionType,
    required this.planStatus,
    required this.sessions,
    required this.planCompleted,
    required this.planTotal,
  });

  int get completedCount =>
      sessions.where((e) => e.status == ReviewSessionStatus.completed).length;

  int get cancelledCount =>
      sessions.where((e) => e.status == ReviewSessionStatus.cancelled).length;

  int get trackedCount =>
      sessions.where((event) => event.status.countsTowardProgress).length;

  int get remainingCount => sessions
      .where(
        (event) =>
            event.status.countsTowardProgress &&
            event.status != ReviewSessionStatus.completed &&
            event.status != ReviewSessionStatus.missed,
      )
      .length;
}

class _GroupedDayScheduleList extends StatelessWidget {
  final List<ReviewEventModel> dayEvents;

  final List<ReviewEventModel> allEvents;

  const _GroupedDayScheduleList({
    required this.dayEvents,
    required this.allEvents,
  });

  List<_PlanDayGroup> _groupEvents() {
    final seen = <String>{};
    final grouped = <String, List<ReviewEventModel>>{};

    for (final event in dayEvents) {
      final key = '${event.planId}/${event.sessionId ?? event.id}';
      if (!seen.add(key)) continue;
      grouped.putIfAbsent(event.planId, () => []).add(event);
    }

    final groups = grouped.entries.map((entry) {
      final sorted = [...entry.value]
        ..sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
      final first = sorted.first;
      final progress = StudyPlanSessionProgress.fromEvents(
        allEvents.where((event) => event.planId == first.planId),
      );
      return _PlanDayGroup(
        planId: first.planId,
        documentTitle: first.documentTitle,
        revisionType: first.mode.label,
        planStatus: first.planStatus,
        sessions: sorted,
        planCompleted: progress.completed,
        planTotal: progress.total,
      );
    }).toList();

    groups.sort((a, b) {
      final aNext = a.sessions.firstWhere(
        (e) => e.status != ReviewSessionStatus.cancelled,
        orElse: () => a.sessions.first,
      );
      final bNext = b.sessions.firstWhere(
        (e) => e.status != ReviewSessionStatus.cancelled,
        orElse: () => b.sessions.first,
      );
      return aNext.scheduledDateTime.compareTo(bNext.scheduledDateTime);
    });

    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groupEvents();
    return ListView.builder(
      key: const PageStorageKey('study-plan-cards'),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      itemCount: groups.length,
      itemBuilder: (context, index) {
        return _PlanGroupCard(
          key: ValueKey('plan_group_${groups[index].planId}'),
          group: groups[index],
          allSessions: allEvents
              .where((event) => event.planId == groups[index].planId)
              .toList(),
        );
      },
    );
  }
}

class _PlanGroupCard extends ConsumerStatefulWidget {
  final _PlanDayGroup group;
  final List<ReviewEventModel> allSessions;

  const _PlanGroupCard({
    super.key,
    required this.group,
    required this.allSessions,
  });

  @override
  ConsumerState<_PlanGroupCard> createState() => _PlanGroupCardState();
}

class _PlanGroupCardState extends ConsumerState<_PlanGroupCard> {
  bool _retrying = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final typography = AppTypography.of(context);
    final group = widget.group;
    final isPaused = group.planStatus == 'paused';
    final tracked = group.planTotal;
    final completed = group.planCompleted;
    final learningProgress = StudyPlanSessionProgress.fromEvents(widget.allSessions, countQuizQuestions: true);
    final preparing = widget.allSessions.any(
      (event) => event.contentState == 'preparing',
    );
    final failure = widget.allSessions
        .where((event) => event.contentState == 'failed')
        .firstOrNull;
    final progress = learningProgress.fraction;
    final statusLabel = failure != null
        ? 'Needs attention'
        : preparing
        ? 'Preparing'
        : isPaused
        ? 'Paused'
        : tracked > 0 && completed == tracked
        ? 'Completed'
        : 'Active';
    final statusColor = failure != null
        ? colors.error
        : preparing || isPaused
        ? AppColors.of(context).warning
        : AppColors.strongAccent(colors);
    final failureCode = failure?.contentErrorCode;
    final canRetry = failureCode != 404 && failureCode != 422;
    final failureMessage = switch (failureCode) {
      404 => 'The original study material is unavailable.',
      422 => 'Adjust the content quantity or select more material.',
      429 => 'The AI service has reached its limit. Try again later.',
      _ => 'Content couldn’t be prepared. Try again.',
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        backgroundColor: colors.surface,
        borderColor: colors.outlineVariant,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      LearningCategoryIcon(
                        group.sessions.first.mode.category,
                        size: 40,
                      ),
                      const SizedBox(width: AppSpacing.sm + 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () => _openSessions(context),
                              child: Text(
                                group.documentTitle,
                                style: typography.titleSmall!.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colors.onSurface,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  group.revisionType,
                                  style: typography.bodySmall!.copyWith(
                                    color: colors.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusLabel,
                                    style: typography.labelSmall!.copyWith(
                                      color: statusColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Plan options',
                        icon: Icon(
                          Icons.more_vert_rounded,
                          color: colors.onSurfaceVariant,
                        ),
                        onSelected: (value) => _managePlan(context, value),
                        itemBuilder: (context) => [
                          const PopupMenuItem<String>(
                            value: 'edit',
                            child: Text('Edit schedule'),
                          ),
                          PopupMenuItem<String>(
                            value: 'pause',
                            child: Text(
                              isPaused ? 'Resume plan' : 'Pause plan',
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete_plan',
                            child: Text(
                              'Delete entire plan',
                              style: TextStyle(color: colors.error),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm + 2),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      semanticsLabel: 'Study plan progress',
                      semanticsValue: '${(progress * 100).round()} percent',
                      minHeight: 6,
                      backgroundColor: colors.outlineVariant.withValues(
                        alpha: 0.45,
                      ),
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          learningProgress.questions
                              ? '${learningProgress.completed} of ${learningProgress.total} answered'
                              : '$completed of $tracked completed',
                          style: typography.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _openSessions(context),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.only(left: 8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                '$tracked ${tracked == 1 ? 'session' : 'sessions'}',
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, size: 18),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (failure != null)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.xs,
                      children: [
                        Text(failureMessage, style: typography.bodySmall),
                        if (canRetry)
                          TextButton(
                            onPressed: _retrying
                                ? null
                                : () => _retryPreparation(context),
                            child: const Text('Retry'),
                          )
                        else if (failureCode == 422)
                          TextButton(
                            onPressed: () => context.pushNamed(
                              RouteNames.studyPlanSetup,
                              queryParameters: {
                                'planId': group.planId,
                                'step': '5',
                              },
                            ),
                            child: const Text('Edit content'),
                          ),
                      ],
                    )
                  else if (preparing)
                    Row(
                      children: [
                        Icon(
                          Icons.hourglass_empty,
                          size: 14,
                          color: colors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Preparing content',
                            style: typography.bodySmall,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openSessions(BuildContext context) {
    context.pushNamed('studyQuizSessions', pathParameters: {'planId': widget.group.planId});
  }

  Future<void> _retryPreparation(BuildContext context) async {
    setState(() => _retrying = true);
    try {
      await ref
          .read(studyPlanApiProvider)
          .retryPlanPreparation(widget.group.planId);
      if (mounted) ref.invalidate(calendarEventsProvider);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showFeedback(
          'Could not retry preparation. Try again shortly.',
          tone: FeedbackTone.error,
        );
      }
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _reconcileReminders(BuildContext context) async {
    ref.invalidate(calendarEventsProvider);
    final enabled = ref.read(notificationPreferenceProvider);
    try {
      await StudyReminders.reconcile(
        await ref.read(calendarEventsProvider.future),
        enabled: enabled,
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showFeedback(
          'Schedule updated. Reminders could not be refreshed automatically.',
          tone: FeedbackTone.error,
        );
      }
    }
  }

  Future<void> _managePlan(BuildContext context, String action) async {
    final planId = widget.group.planId;
    final isPaused = widget.group.planStatus == 'paused';
    if (action == 'edit') {
      context.pushNamed(
        RouteNames.studyPlanSetup,
        queryParameters: {'planId': planId, 'step': '1'},
      );
      return;
    }
    if (action == 'delete_plan') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Delete Study Plan?'),
          content: const Text(
            'This will delete the entire study plan and cancel all future reminders. Recorded completed history is retained.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(
                'Delete plan',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }
    try {
      final status = action == 'delete_plan'
          ? 'deleted'
          : isPaused
          ? 'active'
          : 'paused';
      try {
        await ref.read(studyPlanApiProvider).setStatus(planId, status);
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
            queryParameters: {'planId': planId, 'step': '1'},
          );
          return;
        }
        await ref
            .read(studyPlanApiProvider)
            .setStatus(planId, status, confirmRemaining: true);
      }
      if (!context.mounted) return;
      await _reconcileReminders(context);
    } catch (error) {
      if (context.mounted) {
        if (action == 'pause' &&
            isPaused &&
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
              queryParameters: {'planId': planId, 'step': '1'},
            );
          }
          return;
        }
        ScaffoldMessenger.of(context).showFeedback(
          'Couldn’t update the study schedule. Please try again.',
          tone: FeedbackTone.error,
        );
      }
    }
  }
}
