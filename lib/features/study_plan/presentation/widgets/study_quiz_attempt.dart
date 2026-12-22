import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'study_quiz_card.dart';

class StudyQuizAttempt extends StatelessWidget {
  const StudyQuizAttempt({
    super.key,
    required this.session,
    required this.item,
    required this.now,
    required this.onAnswer,
    this.questionPosition,
    this.questionCount = 1,
    this.multiple = false,
    this.onSubmit,
    this.pending = const {},
    this.saving = false,
    this.error,
    this.onRetry,
  });

  final Map<String, dynamic> session;
  final Map item;
  final DateTime now;
  final ValueChanged<int> onAnswer;
  final int? questionPosition;
  final int questionCount;
  final bool multiple;
  final VoidCallback? onSubmit;
  final Set<int> pending;
  final bool saving;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final options = (item['options'] as List).cast<String>();
    final answers = (session['progress'] as Map?)?['answers'] as Map?;
    final answer = quizIndices(answers?[item['id']]);
    final correct = quizIndices(item['correct']);
    final at =
        DateTime.tryParse(session['at'] as String? ?? '')?.toLocal() ?? now;
    final original =
        DateTime.tryParse(session['original_at'] as String? ?? '')?.toLocal() ??
        at;
    final status = quizStatus(
      at: at,
      now: now,
      status: session['status'] as String?,
      answer: answer,
      correct: correct,
    );
    final saved = answer.isNotEmpty && correct.isNotEmpty;
    final canAnswer =
        status == StudyQuizStatus.unanswered ||
        status == StudyQuizStatus.missed;
    final explanation = item['explanation'] as String?;
    final colors = AppColors.of(context);
    final type = Theme.of(context).textTheme;
    final strong = type.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    final date = MaterialLocalizations.of(
      context,
    ).formatShortMonthDay(original);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        StudyQuizHeading(
          title: session['title'] as String,
          subtitle: Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '$date · ${TimeOfDay.fromDateTime(original).format(context)}',
                    ),
                  ),
                ],
              ),
              StudyQuizBadge(status, showIcon: false),
            ],
          ),
        ),
        const SizedBox(height: 18),
        StudyQuizPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (questionPosition != null) ...[
                Text(
                  'Question $questionPosition of $questionCount',
                  style: type.labelLarge,
                ),
                const SizedBox(height: 4),
              ],
              Text(
                item['question'] as String,
                style: type.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 16),
              for (final (index, option) in options.indexed) ...[
                if (index != 0) const SizedBox(height: 6),
                _option(
                  context,
                  index,
                  option,
                  selected: saved
                      ? answer.contains(index)
                      : pending.contains(index),
                  correct: saved && correct.contains(index),
                  wrong:
                      saved &&
                      answer.contains(index) &&
                      !correct.contains(index),
                  saved: saved,
                  enabled: !saving && !saved && canAnswer,
                ),
              ],
              const SizedBox(height: 8),
              const Divider(),
              if (saved) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: status.background(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status == StudyQuizStatus.correct
                            ? 'Correct answer'
                            : 'Not quite right',
                        style: strong?.copyWith(
                          color: status.foreground(context),
                        ),
                      ),
                      if (status == StudyQuizStatus.incorrect)
                        Text(
                          'Correct answer: ${correct.where((index) => index >= 0 && index < options.length).map((index) => quizOption(index, options[index])).join(', ')}',
                        ),
                      if (explanation != null &&
                          explanation.trim().isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(explanation),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: StudyQuizStatus.correct.foreground(context),
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Answer saved',
                        style: strong?.copyWith(
                          color: StudyQuizStatus.correct.foreground(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (saving)
                const LinearProgressIndicator(semanticsLabel: 'Saving answer')
              else if (error != null) ...[
                Text(
                  error!,
                  style: type.bodyMedium?.copyWith(color: colors.error),
                ),
                if (onRetry != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: onRetry,
                      child: const Text('Retry'),
                    ),
                  ),
              ] else
                Text(switch (status) {
                  StudyQuizStatus.upcoming =>
                    'Available at the scheduled time.',
                  StudyQuizStatus.cancelled =>
                    'This quiz session was cancelled.',
                  _ =>
                    multiple
                        ? 'Select all correct answers'
                        : 'Select one answer',
                }),
              if (multiple && !saved && !saving && canAnswer && error == null)
                FilledButton(
                  onPressed: pending.isEmpty ? null : onSubmit,
                  child: const Text('Submit answer'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _option(
    BuildContext context,
    int index,
    String option, {
    required bool selected,
    required bool correct,
    required bool wrong,
    required bool saved,
    required bool enabled,
  }) {
    final colors = AppColors.of(context);
    final tone = correct
        ? StudyQuizStatus.correct
        : wrong
        ? StudyQuizStatus.incorrect
        : null;
    final accent = tone?.foreground(context) ?? colors.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: tone?.background(context) ?? colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(
            color: tone == null && !selected ? colors.border : accent,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? () => onAnswer(index) : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    correct
                        ? Icons.check_circle
                        : wrong
                        ? Icons.cancel
                        : selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: saved && tone == null
                        ? colors.textSecondary
                        : accent,
                    size: 21,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          quizOption(index, option),
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        if (saved && selected)
                          Text(
                            'Your answer',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
