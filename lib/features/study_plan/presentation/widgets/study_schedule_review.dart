import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_schedule_rules.dart';

class StudyScheduleReview extends StatelessWidget {
  const StudyScheduleReview({
    super.key,
    required this.plan,
    required this.preview,
  });

  final StudyPlanModel plan;
  final StudySchedulePreview preview;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final mode = plan.contentType;
    final totalReviews = preview.sessionCount * plan.itemsPerSession;
    final days = plan.weekdays.toList()..sort();
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final intervalInHours = plan.customIntervalUnit == StudyIntervalUnit.hours;
    final interval = intervalInHours
        ? plan.intervalMinutes ~/ 60
        : plan.intervalMinutes;
    final unit = intervalInHours ? 'hour' : 'minute';
    final start = plan.effectiveStartDate;
    final end = plan.effectiveEndDate;
    final sectionCount = plan.selectedTopics.length;
    final learningItem = switch (mode) {
      LearningMode.quiz => 'MCQ',
      LearningMode.flashcards => 'flashcard',
      LearningMode.summary => 'summary portion',
      LearningMode.keyPoints => 'key point',
      null => 'item',
    };

    String time(int hour, int minute) => localizations.formatTimeOfDay(
      TimeOfDay(hour: hour, minute: minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    String dateWithYear(DateTime date) =>
        '${localizations.formatShortMonthDay(date)}, ${localizations.formatYear(date)}';
    final period = start == null || end == null
        ? 'Choose a study period'
        : start == end
        ? dateWithYear(start)
        : '${start.year == end.year ? localizations.formatShortMonthDay(start) : dateWithYear(start)} – ${dateWithYear(end)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ReviewSection(
          title: 'Study Plan Overview',
          children: [
            _ReviewFact(
              label: 'Study Material',
              value: plan.fileName ?? plan.documentTitle ?? 'Document',
            ),
            _ReviewFacts([
              _ReviewFact(
                label: 'Revision Type',
                value: mode?.label ?? 'Choose a type',
              ),
              _ReviewFact(
                label: 'Duration',
                value: start == null || end == null
                    ? 'Choose a study period'
                    : plan.totalDays == 1
                    ? '1 day'
                    : '${plan.totalDays} days',
              ),
            ]),
            _ReviewFact(label: 'Study Dates', value: period),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _ReviewSection(
          title: 'Study Schedule',
          children: [
            Text(
              preview.sessionCount == 0
                  ? 'No future sessions currently fit.'
                  : '${preview.sessionCount} future ${preview.sessionCount == 1 ? 'session' : 'sessions'}',
              style: AppTypography.of(context).titleMedium!,
            ),
            if (preview.sessionCount > 0)
              Text(
                'Across ${preview.validDays} study ${preview.validDays == 1 ? 'day' : 'days'}',
                style: AppTypography.of(context).bodySmall!,
              ),
            _ReviewFacts([
              _ReviewFact(
                label: 'Time Window',
                value:
                    '${time(plan.activeStartHour, plan.activeStartMinute)} – '
                    '${time(plan.activeEndHour, plan.activeEndMinute)}',
              ),
              _ReviewFact(
                label: 'Study Days',
                value: days.length == 7
                    ? 'Every day'
                    : days.isEmpty
                    ? 'None selected'
                    : days.map((day) => weekdays[day - 1]).join(', '),
              ),
            ]),
            _ReviewFacts([
              _ReviewFact(
                label: 'Frequency',
                value: interval > 0
                    ? 'At least $interval $unit${interval == 1 ? '' : 's'} apart'
                    : 'Choose an interval',
              ),
              _ReviewFact(
                label: 'Daily Limit',
                value: plan.maxNotifications > 0
                    ? 'Max ${plan.maxNotifications} per day'
                    : 'Choose a daily limit',
              ),
            ]),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        _ReviewSection(
          title: 'Content Settings',
          children: [
            if (mode != null)
              _ReviewFacts([
                _ReviewFact(
                  label: 'Per Session',
                  value: _quantity(plan.itemsPerSession, learningItem),
                ),
                _ReviewFact(
                  label: 'Total Review Items',
                  value: _quantity(totalReviews, learningItem),
                ),
              ]),
            if (sectionCount > 0)
              ExpansionTile(
                key: ValueKey(plan.documentId),
                tilePadding: EdgeInsets.zero,
                minTileHeight: 44,
                shape: const Border(),
                collapsedShape: const Border(),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                iconColor: AppColors.of(context).primaryDarkAccent,
                collapsedIconColor: AppColors.primaryDark,
                title: Text(
                  'Content Details',
                  style: AppTypography.of(context).bodyMedium!.copyWith(
                    color: AppColors.of(context).textPrimary,
                  ),
                ),
                subtitle: Text(
                  '$sectionCount selected ${sectionCount == 1 ? 'section' : 'sections'}',
                  style: AppTypography.of(context).bodySmall!,
                ),
                children: [
                  if (mode == LearningMode.quiz)
                    _ReviewFacts([
                      _ReviewFact(
                        label: 'Difficulty',
                        value: plan.quizDifficulty,
                      ),
                      _ReviewFact(
                        label: 'Question Type',
                        value: plan.quizQuestionType,
                      ),
                    ]),
                  if (mode == LearningMode.summary)
                    _ReviewFact(
                      label: 'Summary Length',
                      value: plan.summaryLength,
                    ),
                  if (preview.sessionCount > 1)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        'Study items can repeat across sessions for spaced revision.',
                        style: AppTypography.of(context).bodySmall!,
                      ),
                    ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Source Sections',
                    style: AppTypography.of(context).labelSmall!,
                  ),
                  for (final entry in _sectionNames().entries)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        entry.value > 1
                            ? '${entry.key} · ${entry.value} sections'
                            : entry.key,
                        style: AppTypography.of(context).bodySmall!,
                      ),
                    ),
                ],
              )
            else
              const _ReviewFact(
                label: 'Source Sections',
                value: 'None selected',
              ),
          ],
        ),
      ],
    );
  }

  String _quantity(int count, String item) =>
      '$count $item${count == 1 ? '' : 's'}';

  static final _sourceLabel = RegExp(r'^(.+?) · (\d+) — (.+)$', dotAll: true);

  Map<String, int> _sectionNames() {
    final names = <String, int>{};
    for (final topic in plan.selectedTopics) {
      // Server labels include an index and excerpt. Slide/page excerpts can
      // repeat the heading, while unnamed sections need the excerpt to identify them.
      final parts = _sourceLabel.firstMatch(topic);
      final heading = parts?[1];
      final name = switch (heading) {
        null => topic,
        'Section' => 'Section ${parts![2]} · ${parts[3]}',
        _ => heading,
      };
      names.update(name, (count) => count + 1, ifAbsent: () => 1);
    }
    return names;
  }
}

class _ReviewSection extends StatelessWidget {
  const _ReviewSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.lg,
      vertical: AppSpacing.md,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.xs,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: AppTypography.of(context).titleSmall!),
        ),
        ...children,
      ],
    ),
  );
}

class _ReviewFacts extends StatelessWidget {
  const _ReviewFacts(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(16) > 21;
      final twoColumns = constraints.maxWidth >= 245 && !largeText;
      return Wrap(
        spacing: AppSpacing.lg,
        runSpacing: AppSpacing.xs,
        children: [
          for (final child in children)
            SizedBox(
              width: twoColumns
                  ? (constraints.maxWidth - AppSpacing.lg) / 2
                  : constraints.maxWidth,
              child: child,
            ),
        ],
      );
    },
  );
}

class _ReviewFact extends StatelessWidget {
  const _ReviewFact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: AppTypography.of(context).labelSmall!),
      Text(
        value,
        style: AppTypography.of(
          context,
        ).bodyMedium!.copyWith(color: AppColors.of(context).textPrimary),
      ),
    ],
  );
}
