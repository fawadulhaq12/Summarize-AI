import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_reminders.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';
import '../providers/study_plan_provider.dart';
import '../providers/study_progress_provider.dart';
import '../providers/study_schedule_clock.dart';
import '../widgets/study_quiz_card.dart';

class StudyQuizSessionsScreen extends ConsumerStatefulWidget {
  const StudyQuizSessionsScreen({super.key, required this.planId});
  final String planId;

  @override
  ConsumerState<StudyQuizSessionsScreen> createState() =>
      _StudyQuizSessionsScreenState();
}

class _StudyQuizSessionsScreenState
    extends ConsumerState<StudyQuizSessionsScreen> {
  final _expanded = <String>{};
  final _quizLoads = <(String, int, DateTime), Future<Map<String, dynamic>>>{};
  final _cancelling = <String>{};

  @override
  Widget build(BuildContext context) => Theme(
    data: studySessionTextTheme(context),
    child: Builder(builder: _buildScreen),
  );

  Widget _buildScreen(BuildContext context) {
    final events = ref.watch(syncedStudyEventsProvider);
    final now =
        ref.watch(studyScheduleTickProvider).valueOrNull ??
        ref.read(studyClockProvider)();
    final sessions =
        (events.valueOrNull ?? const <ReviewEventModel>[])
            .where((event) => event.planId == widget.planId)
            .toList()
          ..sort((a, b) => a.scheduledDateTime.compareTo(b.scheduledDateTime));
    final progress = StudyPlanSessionProgress.fromEvents(
      sessions,
      countQuizQuestions: true,
    );
    final attempted = sessions.fold(
      0,
      (total, event) => total + event.quizAnsweredCount,
    );
    final correct = sessions.fold(0, (total, event) => total + event.quizScore);
    final mode = sessions.firstOrNull?.mode;
    final uniform = sessions.every((event) => event.mode == mode);
    final label = progress.questions
        ? 'answered'
        : uniform && mode == LearningMode.summary
        ? 'read'
        : uniform &&
              (mode == LearningMode.flashcards ||
                  mode == LearningMode.keyPoints)
        ? 'reviewed'
        : 'completed';
    final colors = AppColors.of(context);
    final title = Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    return AppScaffold(
      backgroundColor: quizBackground(context),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: AppTransparentAppBar(
          title: 'Study sessions',
          titleColor: studySessionTextColor(context),
          fallbackRouteName: RouteNames.study,
        ),
      ),
      body: sessions.isEmpty
          ? events.isLoading
                ? const Center(
                    child: AppLoading(message: 'Loading study sessions…'),
                  )
                : AppErrorView(
                    message: events.hasError
                        ? 'Couldn’t load study sessions.'
                        : 'No study sessions are available for this plan.',
                    onRetry: () => ref.invalidate(calendarEventsProvider),
                  )
          : RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(calendarEventsProvider);
                try {
                  await ref.read(calendarEventsProvider.future);
                } catch (_) {
                  // Keep the last results visible. The inline retry covers this refresh.
                }
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 7, 12, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: StudyQuizHeading(
                      title: sessions.first.documentTitle,
                      category: sessions.first.mode.category,
                      subtitle: Text(
                        '${progress.completed} of ${progress.total} $label',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Tooltip(
                    message:
                        '${progress.total - progress.completed} ${progress.questions ? 'questions' : 'sessions'} remaining'
                        '${attempted == 0 ? '' : ' · $correct of $attempted attempts correct'}',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: LinearProgressIndicator(
                        value: progress.fraction,
                        minHeight: 14,
                        borderRadius: BorderRadius.circular(12),
                        backgroundColor: colors.successLight,
                        color: colors.foreground(AppColors.studyWizardPrimary),
                        semanticsLabel: 'Study progress',
                      ),
                    ),
                  ),
                  if (events.hasError)
                    TextButton(
                      onPressed: () => ref.invalidate(calendarEventsProvider),
                      child: const Text('Retry refresh'),
                    ),
                  for (final (index, session) in sessions.indexed) ...[
                    if (index == 0 ||
                        !DateUtils.isSameDay(
                          sessions[index - 1].scheduledDateTime,
                          session.scheduledDateTime,
                        ))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 16, 4, 10),
                        child: Text(
                          _sessionDate(context, session.scheduledDateTime),
                          style: title,
                        ),
                      ),
                    _session(context, session, now),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _session(
    BuildContext context,
    ReviewEventModel session,
    DateTime now,
  ) {
    if (session.mode != LearningMode.quiz) {
      return _learningSession(context, session);
    }
    final first = session.quizPreview;
    final batched = session.quizQuestionCount > 1;
    final complete = session.status == ReviewSessionStatus.completed;
    final open = _expanded.contains(session.sessionKey);
    final firstAnswer = quizIndices(first?['answer']);
    final status = batched && complete
        ? (session.quizScore == session.quizQuestionCount
              ? StudyQuizStatus.correct
              : StudyQuizStatus.incorrect)
        : quizStatus(
            at: session.scheduledDateTime,
            now: now,
            status: session.status.name,
            answer: batched ? const [] : firstAnswer,
            correct: quizIndices(first?['correct']),
          );
    final canAttempt =
        session.contentReady &&
        !complete &&
        (status == StudyQuizStatus.unanswered ||
            status == StudyQuizStatus.missed);
    void toggle() => setState(() {
      if (!_expanded.add(session.sessionKey)) {
        _expanded.remove(session.sessionKey);
      }
    });
    return StudyQuizPanel(
      padding: const EdgeInsets.fromLTRB(14, 2, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: toggle,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        TimeOfDay.fromDateTime(
                          session.scheduledDateTime,
                        ).format(context),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      StudyQuizBadge(status),
                    ],
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: open ? 'Collapse session' : 'Expand session',
                onPressed: toggle,
                icon: Icon(
                  open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                ),
              ),
            ],
          ),
          Text(
            first?['question'] as String? ??
                (session.preview.isNotEmpty
                    ? session.preview
                    : session.contentState == 'failed'
                    ? 'Quiz content unavailable'
                    : 'Preparing quiz…'),
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(fontSize: 14, height: 1.4),
          ),
          if (batched && !open)
            Text(
              '${session.quizAnsweredCount} of ${session.quizQuestionCount} questions answered',
            ),
          if (open && batched)
            _batch(context, session, now)
          else if (open && first != null)
            _questionDetails(
              context,
              session,
              first,
              firstAnswer,
              expanded: true,
            ),
          if (canAttempt && !open) _quizLink(context, session, 'Attempt quiz'),
          if (open &&
              !complete &&
              session.status != ReviewSessionStatus.cancelled)
            _cancelLink(context, session),
        ],
      ),
    );
  }

  Widget _learningSession(BuildContext context, ReviewEventModel event) {
    final completed = event.status == ReviewSessionStatus.completed;
    final cancelled = event.status == ReviewSessionStatus.cancelled;
    final summary = event.mode == LearningMode.summary;
    final open = _expanded.contains(event.sessionKey);
    final label = cancelled
        ? 'Cancelled'
        : completed
        ? (summary ? 'Read' : 'Reviewed')
        : (summary ? 'Unread' : 'Not reviewed');
    final status = cancelled
        ? StudyQuizStatus.cancelled
        : completed
        ? StudyQuizStatus.correct
        : StudyQuizStatus.unanswered;
    final action = switch (event.mode) {
      LearningMode.summary => completed ? 'View summary' : 'Read summary',
      LearningMode.flashcards =>
        completed ? 'View flashcards' : 'Review flashcards',
      LearningMode.keyPoints =>
        completed ? 'View key points' : 'Review key points',
      _ => 'View session',
    };
    return StudyQuizPanel(
      padding: const EdgeInsets.fromLTRB(14, 2, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _toggle(event),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        TimeOfDay.fromDateTime(
                          event.scheduledDateTime,
                        ).format(context),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      StudyQuizBadge(status, label: label),
                    ],
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: open ? 'Collapse session' : 'Expand session',
                icon: Icon(
                  open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                ),
                onPressed: () => _toggle(event),
              ),
            ],
          ),
          if (!open || !event.contentReady)
            Text(
              event.learningPreview.isNotEmpty
                  ? event.learningPreview
                  : event.preview.isNotEmpty
                  ? event.preview
                  : event.contentState == 'failed'
                  ? 'Learning content unavailable'
                  : 'Preparing content…',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontSize: 14, height: 1.4),
            ),
          if (event.assignedCount > 1 &&
              (event.mode == LearningMode.flashcards ||
                  event.reviewedCount > 0))
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${completed ? event.assignedCount : event.reviewedCount} of ${event.assignedCount} ${event.mode == LearningMode.flashcards
                    ? 'cards reviewed'
                    : event.mode == LearningMode.summary
                    ? 'sections read'
                    : 'points reviewed'}',
              ),
            ),
          if (open && event.contentReady) _learningDetails(context, event),
          if (event.contentReady && !cancelled)
            _quizLink(context, event, action),
          if (open && !completed && !cancelled) _cancelLink(context, event),
        ],
      ),
    );
  }

  String _sessionDate(BuildContext context, DateTime date) {
    final localizations = MaterialLocalizations.of(context);
    if (Localizations.localeOf(context).languageCode != 'en') {
      return localizations.formatFullDate(date);
    }
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  void _toggle(ReviewEventModel event) => setState(() {
    if (!_expanded.add(event.sessionKey)) _expanded.remove(event.sessionKey);
  });

  Widget _learningDetails(BuildContext context, ReviewEventModel event) {
    final key = (
      event.sessionKey,
      event.reviewedCount,
      event.scheduledDateTime,
    );
    final data = _quizLoads.putIfAbsent(
      key,
      () => ref
          .read(studyPlanApiProvider)
          .session(event.planId, event.sessionId ?? event.id),
    );
    return FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.hasError && !snapshot.hasData) {
          return TextButton(
            onPressed: () => setState(() => _quizLoads.remove(key)),
            child: const Text('Couldn’t load material. Retry'),
          );
        }
        if (!snapshot.hasData) {
          return const LinearProgressIndicator(
            semanticsLabel: 'Loading study material',
          );
        }
        final details = snapshot.data!;
        final items = (details['items'] as List).cast<Map>();
        final reviewed =
            ((details['progress'] as Map?)?['reviewed'] as List? ?? const [])
                .toSet();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item) in items.indexed) ...[
              if (index > 0) const Divider(),
              if (event.mode == LearningMode.summary) ...[
                Text(
                  item['title'] as String,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                for (final paragraph in item['paragraphs'] as List)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(paragraph as String),
                  ),
              ] else if (event.mode == LearningMode.flashcards) ...[
                Text(item['front'] as String),
                if (items.length > 1)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: StudyQuizBadge(
                      reviewed.contains(item['id'])
                          ? StudyQuizStatus.correct
                          : StudyQuizStatus.unanswered,
                      label: reviewed.contains(item['id'])
                          ? 'Reviewed'
                          : 'Not reviewed',
                    ),
                  ),
              ] else
                Text('${index + 1}. ${item['point']}'),
              const SizedBox(height: 6),
            ],
          ],
        );
      },
    );
  }

  Widget _cancelLink(BuildContext context, ReviewEventModel event) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      key: ValueKey('cancel-${event.sessionKey}'),
      onPressed: _cancelling.contains(event.sessionKey)
          ? null
          : () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (dialog) => AlertDialog(
                  title: const Text('Cancel this session?'),
                  content: const Text(
                    'This session and its reminder will be cancelled.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Keep session'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Cancel session'),
                    ),
                  ],
                ),
              );
              if (!mounted ||
                  confirmed != true ||
                  !_cancelling.add(event.sessionKey)) {
                return;
              }
              setState(() {});
              try {
                await ref
                    .read(studyPlanApiProvider)
                    .cancelSession(event.planId, event.sessionId ?? event.id);
                if (!mounted) return;
                ref.invalidate(calendarEventsProvider);
                ref.invalidate(studyProgressProvider);
                ref.invalidate(notificationsListProvider);
                final enabled = ref.read(notificationPreferenceProvider);
                await StudyReminders.reconcile(
                  await ref.read(calendarEventsProvider.future),
                  enabled: enabled,
                );
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showFeedback(
                    'Couldn’t update the session. Try again.',
                    tone: FeedbackTone.error,
                  );
                }
              } finally {
                if (mounted) {
                  setState(() => _cancelling.remove(event.sessionKey));
                }
              }
            },
      child: const Text('Cancel session'),
    ),
  );

  Widget _batch(BuildContext context, ReviewEventModel event, DateTime now) {
    final key = (
      event.sessionKey,
      event.quizAnsweredCount,
      event.scheduledDateTime,
    );
    final api = ref.read(studyPlanApiProvider);
    final data = _quizLoads.putIfAbsent(
      key,
      () => api.session(event.planId, event.sessionId ?? event.id),
    );
    return FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          if (snapshot.hasError) {
            return Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => setState(() => _quizLoads.remove(key)),
                child: const Text('Couldn’t load questions. Retry'),
              ),
            );
          }
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(semanticsLabel: 'Loading questions'),
          );
        }
        final details = snapshot.data!;
        final answers =
            (details['progress'] as Map?)?['answers'] as Map? ?? const {};
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, item)
                in (details['items'] as List).cast<Map>().indexed) ...[
              const Divider(),
              if (index != 0) Text(item['question'] as String),
              StudyQuizBadge(
                quizStatus(
                  at: event.scheduledDateTime,
                  now: now,
                  status: event.status.name,
                  answer: quizIndices(answers[item['id']]),
                  correct: quizIndices(item['correct']),
                ),
              ),
              _questionDetails(
                context,
                event,
                item,
                quizIndices(answers[item['id']]),
                expanded: true,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _questionDetails(
    BuildContext context,
    ReviewEventModel session,
    Map item,
    List<int> answer, {
    required bool expanded,
  }) {
    final options =
        (item['options'] as List?)?.whereType<String>().toList() ??
        const <String>[];
    final correct = quizIndices(item['correct']);
    final wasCorrect =
        answer.isNotEmpty &&
        answer.length == correct.length &&
        answer.toSet().containsAll(correct);
    final explanation = item['explanation'] as String?;
    final canAttempt =
        session.contentReady &&
        session.status != ReviewSessionStatus.cancelled &&
        !session.scheduledDateTime.isAfter(ref.read(studyClockProvider)());
    final type = Theme.of(context).textTheme;
    Widget option(int index) {
      final selected = answer.contains(index);
      final right = answer.isNotEmpty && correct.contains(index);
      final tone = right
          ? StudyQuizStatus.correct
          : selected
          ? StudyQuizStatus.incorrect
          : null;
      return Container(
        margin: const EdgeInsets.only(top: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: tone?.background(context),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            if (tone != null) ...[
              Icon(tone.icon, color: tone.foreground(context), size: 18),
              const SizedBox(width: 9),
            ],
            Expanded(
              child: Text(
                quizOption(index, options[index]),
                style: type.bodyMedium,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (expanded && options.isNotEmpty) ...[
          const SizedBox(height: 8),
          if (answer.isNotEmpty)
            Text(
              'Your answer',
              style: type.labelLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
          for (var index = 0; index < options.length; index++)
            if (answer.isEmpty || answer.contains(index)) option(index),
          if (answer.isNotEmpty && correct.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    size: 18,
                    color: StudyQuizStatus.correct.foreground(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      wasCorrect
                          ? 'Correct answer'
                          : 'Correct answer: ${correct.where((index) => index >= 0 && index < options.length).map((index) => quizOption(index, options[index])).join(', ')}',
                      style: type.labelLarge?.copyWith(
                        color: _quizLinkColor(context),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (answer.isNotEmpty &&
              explanation != null &&
              explanation.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(explanation),
            ),
        ],
        if (answer.isNotEmpty || canAttempt)
          _quizLink(
            context,
            session,
            answer.isEmpty ? 'Attempt quiz' : 'View quiz',
            item['id'] as String?,
          ),
      ],
    );
  }

  Color _quizLinkColor(BuildContext context) => AppColors.of(context).isDark
      ? StudyQuizStatus.correct.foreground(context)
      : const Color(0xFF143E04);

  Widget _quizLink(
    BuildContext context,
    ReviewEventModel session,
    String label, [
    String? questionId,
  ]) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton(
      key: ValueKey('${session.sessionKey}-$label-$questionId'),
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        foregroundColor: _quizLinkColor(context),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w800,
          decoration: TextDecoration.underline,
        ),
      ),
      onPressed: () => context.pushNamed(
        'studySession',
        pathParameters: {
          'planId': session.planId,
          'sessionId': session.sessionId ?? session.id,
        },
        queryParameters: {
          'quizSessions': '1',
          if (questionId != null) 'question': questionId,
        },
      ),
      child: Text(label),
    ),
  );
}
