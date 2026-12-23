import '../../../../core/widgets/app_feedback.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/api_study_plan_repository.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/services/study_reminders.dart';
import '../providers/study_plan_provider.dart';
import '../providers/study_progress_provider.dart';
import '../providers/study_schedule_clock.dart';
import '../widgets/study_quiz_attempt.dart';
import '../widgets/study_quiz_card.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';

class StudySessionScreen extends ConsumerStatefulWidget {
  const StudySessionScreen({
    super.key,
    required this.planId,
    required this.sessionId,
    this.fromNotification = false,
    this.fromInbox = false,
    this.fromQuizSessions = false,
    this.questionId,
  });
  final String planId;
  final String sessionId;
  final bool fromNotification;
  final bool fromInbox;
  final bool fromQuizSessions;
  final String? questionId;

  @override
  ConsumerState<StudySessionScreen> createState() => _StudySessionScreenState();
}

class _StudySessionScreenState extends ConsumerState<StudySessionScreen> {
  Map<String, dynamic>? _session;
  String? _loadError;
  bool _needsLogin = false;
  bool _saving = false;
  bool _revealed = false;
  int _cardIndex = 0;
  Set<int> _pendingQuizAnswers = {};
  String? _selectedQuizId;
  bool _notificationOpened = false;
  String? _quizSaveError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _recordNotificationOpen() async {
    try {
      await ref
          .read(studyPlanApiProvider)
          .updateHistory('${widget.planId}/${widget.sessionId}');
      if (mounted) ref.invalidate(notificationsListProvider);
    } catch (_) {
      // A missing delivery receipt or temporary failure should not block review.
    }
  }

  Future<void> _load({bool keepVisible = false}) async {
    setState(() {
      _loadError = null;
      _needsLogin = false;
    });
    try {
      final session = await ref
          .read(studyPlanApiProvider)
          .session(widget.planId, widget.sessionId);
      if (!mounted) return;
      if (widget.fromNotification && !_notificationOpened) {
        _notificationOpened = true;
        unawaited(_recordNotificationOpen());
      }
      setState(() {
        _session = session;
        if (!keepVisible && session['mode'] == 'flashcards') {
          final items = (session['items'] as List).cast<Map>();
          final reviewed =
              ((session['progress'] as Map?)?['reviewed'] as List? ?? const [])
                  .toSet();
          final next = items.indexWhere(
            (item) => !reviewed.contains(item['id']),
          );
          _cardIndex = next < 0 ? 0 : next;
        }
        if (session['mode'] == 'quiz') {
          final items = (session['items'] as List).cast<Map>();
          final answers = _quizAnswers(session);
          final requested = _selectedQuizId ?? widget.questionId;
          final index = items.indexWhere((item) => item['id'] == requested);
          final next = items.indexWhere(
            (item) => !answers.containsKey(item['id']),
          );
          if (items.isNotEmpty) {
            _selectedQuizId =
                items[index >= 0
                        ? index
                        : next >= 0
                        ? next
                        : 0]['id']
                    as String;
          }
        }
      });
      if (StudyReminders.supported) {
        try {
          await StudyReminders.channel.invokeMethod<void>(
            'ackTap',
            '${widget.planId}/${widget.sessionId}'
                '${widget.questionId == null ? '' : '/${widget.questionId}'}',
          );
        } catch (_) {
          // The session is already open. A native acknowledgement can be retried.
        }
      }
    } catch (error) {
      if (mounted && (!keepVisible || _session == null)) {
        setState(() {
          _loadError = _message(error);
          _needsLogin = error is StudyPlanAuthException;
        });
      }
    }
  }

  String _message(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  Future<void> _save(
    Map<String, dynamic> payload, {
    bool singleAnswer = false,
    bool inlineQuizFeedback = false,
  }) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _quizSaveError = null;
    });
    final owner = ref.read(authNotifierProvider).valueOrNull?.id;
    try {
      final session = await ref
          .read(studyPlanApiProvider)
          .progress(
            widget.planId,
            widget.sessionId,
            payload,
            singleAnswer: singleAnswer,
          );
      if (!mounted) return;
      if (ref.read(authNotifierProvider).valueOrNull?.id != owner) return;
      final completed = (session['progress'] as Map?)?['completed'] == true;
      if (completed) {
        final cache = ref.read(
          confirmedStudyCompletionsProvider(owner).notifier,
        );
        cache.state = {...cache.state, '${widget.planId}/${widget.sessionId}'};
      }
      setState(() => _session = session);
      ref.invalidate(calendarEventsProvider);
      ref.invalidate(studyProgressProvider);
      ref.invalidate(notificationsListProvider);
      if (completed && widget.fromInbox && session['mode'] != 'quiz') {
        _returnToInbox();
      }
    } catch (error) {
      if (mounted) {
        if (inlineQuizFeedback) {
          setState(() {
            _needsLogin = error is StudyPlanAuthException;
            _quizSaveError = _needsLogin
                ? 'Your session expired. Sign in to save your answer.'
                : 'Couldn’t confirm your answer was saved. Try again.';
          });
        } else {
          ScaffoldMessenger.of(
            context,
          ).showFeedback(_message(error), tone: FeedbackTone.error);
        }
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _returnToInbox() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(RouteNames.notifications);
    }
  }

  void _returnToQuizSessions() {
    final router = GoRouter.maybeOf(context);
    if (widget.fromQuizSessions && router?.canPop() == true) {
      router!.pop();
    } else {
      router?.goNamed(
        'studyQuizSessions',
        pathParameters: {'planId': widget.planId},
      );
    }
  }

  Map _quizAnswers(Map<String, dynamic> session) =>
      (session['progress'] as Map?)?['answers'] as Map? ?? const {};

  void _submitQuizAnswer(Map item, Set<int> answers) {
    if (_saving || answers.isEmpty) return;
    setState(() => _pendingQuizAnswers = answers);
    unawaited(
      _save(
        {
          'answers': {item['id']: answers.toList()},
        },
        singleAnswer: true,
        inlineQuizFeedback: true,
      ),
    );
  }

  Widget _quiz(BuildContext context, Map<String, dynamic> session) {
    final items = (session['items'] as List).cast<Map>();
    final selected = items.indexWhere((item) => item['id'] == _selectedQuizId);
    final question = items[selected < 0 ? 0 : selected];
    final answers = _quizAnswers(session);
    final saved = answers.containsKey(question['id']);
    final multiple = session['quiz_type'] == 'Multiple-Answer Multiple Choice';
    final next = items.indexWhere((item) => !answers.containsKey(item['id']));
    ref.listen(syncedStudyEventsProvider, (_, update) {
      if (_saving) return;
      for (final event in update.valueOrNull ?? []) {
        if (event.sessionKey == '${widget.planId}/${widget.sessionId}' &&
            event.quizAnsweredCount > answers.length) {
          unawaited(_load(keepVisible: true));
          break;
        }
      }
    });
    final now =
        ref.watch(studyScheduleTickProvider).valueOrNull ??
        ref.read(studyClockProvider)();
    final done = FilledButton(
      onPressed: _returnToQuizSessions,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        foregroundColor: Colors.white,
        backgroundColor: AppColors.studyWizardPrimary,
      ),
      child: const Text('Done'),
    );
    return AppScaffold(
      backgroundColor: quizBackground(context),
      appBar: AppTransparentAppBar(
        title: 'Quiz',
        titleColor: studySessionTextColor(context),
        onBackPressed: () {
          final router = GoRouter.maybeOf(context);
          if (router?.canPop() == true) {
            router!.pop();
          } else {
            _returnToQuizSessions();
          }
        },
      ),
      body: StudyQuizAttempt(
        session: session,
        item: question,
        questionPosition: items.length > 1
            ? (selected < 0 ? 1 : selected + 1)
            : null,
        questionCount: items.length,
        now: now,
        onAnswer: (answer) {
          if (multiple) {
            setState(() {
              final selected = {..._pendingQuizAnswers};
              if (!selected.add(answer)) selected.remove(answer);
              _pendingQuizAnswers = selected;
              _quizSaveError = null;
            });
          } else {
            _submitQuizAnswer(question, {answer});
          }
        },
        multiple: multiple,
        onSubmit: multiple
            ? () => _submitQuizAnswer(question, _pendingQuizAnswers)
            : null,
        pending: _pendingQuizAnswers,
        saving: _saving,
        error: _quizSaveError,
        onRetry: _pendingQuizAnswers.isEmpty
            ? null
            : _needsLogin
            ? () => ref.read(authNotifierProvider.notifier).signOut()
            : () => _submitQuizAnswer(question, _pendingQuizAnswers),
      ),
      bottomNavigationBar: !saved
          ? null
          : SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: next < 0
                  ? done
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed: () => setState(() {
                            _selectedQuizId = items[next]['id'] as String;
                            _pendingQuizAnswers = {};
                            _quizSaveError = null;
                          }),
                          child: const Text('Next question'),
                        ),
                        TextButton(
                          onPressed: _returnToQuizSessions,
                          child: const Text('Done'),
                        ),
                      ],
                    ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      Theme(data: studySessionTextTheme(context), child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final session = _session;
    if (_loadError == null &&
        session != null &&
        session['mode'] == 'quiz' &&
        (session['items'] as List).isNotEmpty) {
      return _quiz(context, session);
    }
    final mode = session == null
        ? null
        : LearningMode.values.byName(session['mode'] as String);
    final completed = (session?['progress'] as Map?)?['completed'] == true;
    final reviewedCount =
        ((session?['progress'] as Map?)?['reviewed'] as List?)?.length ?? 0;
    if (session != null &&
        mode != null &&
        mode != LearningMode.quiz &&
        !completed) {
      ref.listen(syncedStudyEventsProvider, (_, next) {
        if (_saving) return;
        for (final event in next.valueOrNull ?? const <ReviewEventModel>[]) {
          if (event.sessionKey == '${widget.planId}/${widget.sessionId}' &&
              (event.status == ReviewSessionStatus.completed ||
                  event.reviewedCount > reviewedCount)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_saving) unawaited(_load(keepVisible: true));
            });
            break;
          }
        }
      });
    }
    return AppScaffold(
      backgroundColor: quizBackground(context),
      appBar: AppTransparentAppBar(
        title: mode?.label ?? 'Study Session',
        titleColor: studySessionTextColor(context),
        fallbackRouteName: widget.fromInbox
            ? RouteNames.notifications
            : RouteNames.revisionCalendar,
        onBackPressed: widget.fromQuizSessions ? _returnToQuizSessions : null,
      ),
      bottomNavigationBar:
          completed && mode != null && mode != LearningMode.quiz
          ? SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(
                onPressed: widget.fromInbox
                    ? _returnToInbox
                    : _returnToQuizSessions,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: AppColors.studyWizardPrimary,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  widget.fromInbox ? 'Back to Notifications' : 'Done',
                ),
              ),
            )
          : null,
      body: _loadError != null
          ? AppErrorView(
              message: _loadError!,
              retryLabel: _needsLogin ? 'Sign In' : 'Try Again',
              onRetry: _needsLogin
                  ? () => ref.read(authNotifierProvider.notifier).signOut()
                  : _load,
            )
          : session == null
          ? const Center(
              child: AppLoading(message: 'Loading study material...'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                StudyQuizHeading(
                  title: session['title'] as String,
                  category: mode!.category,
                  subtitle: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (DateTime.tryParse(
                            session['original_at'] as String? ??
                                session['at'] as String? ??
                                '',
                          )?.toLocal()
                          case final at?)
                        Text(
                          '${MaterialLocalizations.of(context).formatShortMonthDay(at)} · ${TimeOfDay.fromDateTime(at).format(context)}',
                        ),
                      StudyQuizBadge(
                        completed
                            ? StudyQuizStatus.correct
                            : session['status'] == 'cancelled'
                            ? StudyQuizStatus.cancelled
                            : StudyQuizStatus.unanswered,
                        label: session['status'] == 'cancelled'
                            ? 'Cancelled'
                            : mode == LearningMode.summary
                            ? completed
                                  ? 'Read'
                                  : 'Unread'
                            : completed
                            ? 'Reviewed'
                            : 'Not reviewed',
                        showIcon: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!(widget.fromNotification && mode == LearningMode.quiz) &&
                    session['status'] != 'completed' &&
                    session['plan_status'] == 'active' &&
                    DateTime.tryParse(
                          session['at'] as String? ?? '',
                        )?.isBefore(DateTime.now()) ==
                        true) ...[
                  TextButton.icon(
                    onPressed: _saving ? null : _reschedule,
                    icon: const Icon(Icons.schedule),
                    label: const Text('Reschedule this session'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                ..._content(mode, session),
              ],
            ),
    );
  }

  Future<void> _reschedule() async {
    setState(() => _saving = true);
    try {
      final api = ref.read(studyPlanApiProvider);
      final options = await api.rescheduleOptions(
        widget.planId,
        widget.sessionId,
      );
      if (!mounted) return;
      if (options.isEmpty) {
        ScaffoldMessenger.of(context).showFeedback(
          'No available times remain in this study period. Edit the plan to add a suitable window.',
          tone: FeedbackTone.info,
        );
        return;
      }
      final selected = await showDialog<DateTime>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: const Text('Choose a future study time'),
          children: [
            for (final time in options)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(dialog, time),
                child: Text(
                  '${MaterialLocalizations.of(dialog).formatMediumDate(time)} · ${TimeOfDay.fromDateTime(time).format(dialog)}',
                ),
              ),
          ],
        ),
      );
      if (selected == null || !mounted) return;
      await api.rescheduleSession(widget.planId, widget.sessionId, selected);
      if (!mounted) return;
      ref.invalidate(calendarEventsProvider);
      ref.invalidate(notificationsListProvider);
      ref.invalidate(studyProgressProvider);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showFeedback(_message(error), tone: FeedbackTone.error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<Widget> _content(LearningMode mode, Map<String, dynamic> session) {
    final items = (session['items'] as List).cast<Map>();
    final progress = session['progress'] as Map;
    final completed = progress['completed'] == true;
    final cancelled = session['status'] == 'cancelled';
    if (mode == LearningMode.flashcards) {
      final card = items[_cardIndex];
      final reviewed = Set<String>.from(
        (progress['reviewed'] as List?) ?? const [],
      );
      return [
        Text(
          'Card ${_cardIndex + 1} of ${items.length} · ${reviewed.length} reviewed',
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: LinearProgressIndicator(
            value: reviewed.length / items.length,
            minHeight: 10,
            color: AppColors.of(
              context,
            ).foreground(AppColors.studyWizardPrimary),
            backgroundColor: AppColors.of(context).successLight,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        StudyQuizPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                card['front'] as String,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_revealed) ...[
                const SizedBox(height: AppSpacing.md),
                Text(card['back'] as String),
                const SizedBox(height: AppSpacing.sm),
                _reference(card),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (!_revealed)
          AppButton(
            label: 'Reveal Answer',
            onPressed: () => setState(() => _revealed = true),
          )
        else
          AppButton(
            label: reviewed.contains(card['id']) ? 'Reviewed' : 'Mark Reviewed',
            isLoading: _saving,
            onPressed: cancelled || reviewed.contains(card['id'])
                ? null
                : () => _save({
                    'reviewed': [card['id']],
                  }),
          ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: AppButton.outline(
                label: 'Previous',
                onPressed: _cardIndex == 0 ? null : () => _move(-1),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppButton.outline(
                label: 'Next',
                onPressed: _cardIndex + 1 == items.length
                    ? null
                    : () => _move(1),
              ),
            ),
          ],
        ),
      ];
    }
    return [
      StudyQuizPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item) in items.indexed) ...[
              if (index > 0) const Divider(),
              if (mode == LearningMode.summary) ...[
                Text(
                  item['title'] as String,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.md),
                for (final paragraph in item['paragraphs'] as List)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Text(paragraph as String),
                  ),
              ] else
                Text('${index + 1}. ${item['point']}'),
              const SizedBox(height: AppSpacing.sm),
              _reference(item),
            ],
            if (completed) ...[
              const Divider(),
              Text(
                mode == LearningMode.summary
                    ? 'Summary read'
                    : 'Key points reviewed',
                style: TextStyle(
                  color: StudyQuizStatus.correct.foreground(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
      if (!completed && !cancelled) ...[
        const SizedBox(height: 16),
        AppButton(
          label: mode == LearningMode.summary
              ? (completed ? 'Read' : 'Mark as Read')
              : (completed ? 'Reviewed' : 'Mark Reviewed'),
          isLoading: _saving,
          onPressed: () =>
              _save({'reviewed': items.map((item) => item['id']).toList()}),
        ),
      ],
    ];
  }

  void _move(int delta) => setState(() {
    _cardIndex += delta;
    _revealed = false;
  });

  Widget _reference(Map item) => Text(
    item['reference'] as String? ?? '',
    style: Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: studySessionTextColor(context)),
  );
}
