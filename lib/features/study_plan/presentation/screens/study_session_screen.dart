import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/api_study_plan_repository.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_reminders.dart';
import '../providers/study_plan_provider.dart';
import '../providers/study_progress_provider.dart';
import '../../../notifications/presentation/providers/notifications_provider.dart';

class StudySessionScreen extends ConsumerStatefulWidget {
  const StudySessionScreen({
    super.key,
    required this.planId,
    required this.sessionId,
  });
  final String planId;
  final String sessionId;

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
  final _answers = <String, Set<int>>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loadError = null;
      _needsLogin = false;
    });
    try {
      final session = await ref
          .read(studyPlanApiProvider)
          .session(widget.planId, widget.sessionId);
      if (!mounted) return;
      setState(() {
        _session = session;
        final savedAnswers = (session['progress'] as Map?)?['answers'] as Map?;
        if (savedAnswers != null) {
          _answers.addAll(
            savedAnswers.map(
              (id, choices) =>
                  MapEntry(id as String, Set<int>.from(choices as List)),
            ),
          );
        }
      });
      if (StudyReminders.supported) {
        try {
          await StudyReminders.channel.invokeMethod<void>(
            'ackTap',
            '${widget.planId}/${widget.sessionId}',
          );
        } catch (_) {
          // The session is already open. A native acknowledgement can be retried.
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = _message(error);
          _needsLogin = error is StudyPlanAuthException;
        });
      }
    }
  }

  String _message(Object error) =>
      error.toString().replaceFirst('Exception: ', '');

  Future<void> _save(Map<String, dynamic> payload) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final session = await ref
          .read(studyPlanApiProvider)
          .progress(widget.planId, widget.sessionId, payload);
      if (!mounted) return;
      setState(() => _session = session);
      ref.invalidate(calendarEventsProvider);
      ref.invalidate(studyProgressProvider);
      ref.invalidate(notificationsListProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    final mode = session == null
        ? null
        : LearningMode.values.byName(session['mode'] as String);
    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: mode?.label ?? 'Study Session',
        fallbackRouteName: RouteNames.revisionCalendar,
      ),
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
              padding: AppSpacing.paddingLg,
              children: [
                Text(
                  session['title'] as String,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                if (session['status'] != 'completed' &&
                    session['plan_status'] == 'active' &&
                    DateTime.parse(
                      session['at'] as String,
                    ).isBefore(DateTime.now())) ...[
                  TextButton.icon(
                    onPressed: _saving ? null : _reschedule,
                    icon: const Icon(Icons.schedule),
                    label: const Text('Reschedule this session'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                ..._content(mode!, session),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No available times remain in this study period. Edit the plan to add a suitable window.',
            ),
          ),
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
        ).showSnackBar(SnackBar(content: Text(_message(error))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  List<Widget> _content(LearningMode mode, Map<String, dynamic> session) {
    final items = (session['items'] as List).cast<Map>();
    final progress = session['progress'] as Map;
    final completed = progress['completed'] == true;
    if (mode == LearningMode.quiz) {
      final multiple =
          session['quiz_type'] == 'Multiple-Answer Multiple Choice';
      return [
        if (completed)
          Text(
            'Score: ${progress['score']} / ${progress['out_of']}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        for (final (index, item) in items.indexed)
          _question(index, item, progress, completed, multiple),
        if (!completed)
          AppButton(
            label: 'Submit Answers',
            isLoading: _saving,
            onPressed: _answers.length != items.length
                ? null
                : () => _save({
                    'answers': _answers.map(
                      (key, values) => MapEntry(key, values.toList()),
                    ),
                  }),
          ),
      ];
    }
    if (mode == LearningMode.flashcards) {
      final card = items[_cardIndex];
      final reviewed = Set<String>.from(
        (progress['reviewed'] as List?) ?? const [],
      );
      return [
        Text(
          'Card ${_cardIndex + 1} of ${items.length} · ${reviewed.length} reviewed',
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          backgroundColor: Theme.of(context).colorScheme.surface,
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
            onPressed: reviewed.contains(card['id'])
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
      for (final (index, item) in items.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: AppCard(
            backgroundColor: Theme.of(context).colorScheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mode == LearningMode.summary) ...[
                  Text(
                    item['title'] as String,
                    style: Theme.of(context).textTheme.titleMedium,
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
            ),
          ),
        ),
      AppButton(
        label: completed ? 'Reviewed' : 'Mark Reviewed',
        isLoading: _saving,
        onPressed: completed
            ? null
            : () =>
                  _save({'reviewed': items.map((item) => item['id']).toList()}),
      ),
    ];
  }

  void _move(int delta) => setState(() {
    _cardIndex += delta;
    _revealed = false;
  });

  Widget _reference(Map item) => Text(
    item['reference'] as String? ?? '',
    style: Theme.of(context).textTheme.labelSmall,
  );

  Widget _question(
    int index,
    Map item,
    Map progress,
    bool completed,
    bool multiple,
  ) {
    final id = item['id'] as String;
    final correct = Set<int>.from((item['correct'] as List?) ?? const []);
    final submitted = Set<int>.from(
      (progress['answers'] as Map?)?[id] as List? ?? const [],
    );
    final selected = completed ? submitted : _answers[id] ?? const <int>{};
    final options = item['options'] as List;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        backgroundColor: Theme.of(context).colorScheme.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${index + 1}. ${item['question']}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final (option, value) in options.indexed)
              CheckboxListTile(
                title: Text(value as String),
                value: selected.contains(option),
                onChanged: completed || _saving
                    ? null
                    : (checked) {
                        setState(() {
                          if (!multiple) {
                            _answers[id] = {option};
                            return;
                          }
                          final picks = {...selected};
                          if (checked == true) {
                            picks.add(option);
                          } else {
                            picks.remove(option);
                          }
                          if (picks.isEmpty) {
                            _answers.remove(id);
                          } else {
                            _answers[id] = picks;
                          }
                        });
                      },
              ),
            if (completed) ...[
              Text(
                correct.length == submitted.length &&
                        correct.containsAll(submitted)
                    ? 'Correct'
                    : 'Incorrect',
              ),
              Text('Answer: ${correct.map((i) => options[i]).join(', ')}'),
              Text(item['explanation'] as String),
              _reference(item),
            ],
          ],
        ),
      ),
    );
  }
}
