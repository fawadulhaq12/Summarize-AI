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
    this.onEdit,
    this.coverageDetails,
  });

  final StudyPlanModel plan;
  final StudySchedulePreview preview;
  final ValueChanged<int>? onEdit;
  final Widget? coverageDetails;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final dates = MaterialLocalizations.of(context);
    final start = plan.effectiveStartDate;
    final end = plan.effectiveEndDate;
    final mode = plan.contentType;
    final title = plan.fileName ?? plan.documentTitle ?? 'Study material';
    final totalItems = preview.sessionCount * plan.itemsPerSession;
    final slots = preview.slots;
    final dailyCounts =
        preview.slotsByDay.values
            .where((day) => day.isNotEmpty)
            .map((day) => day.length)
            .toList()
          ..sort();
    final daily = dailyCounts.isEmpty
        ? '0'
        : dailyCounts.first == dailyCounts.last
        ? '${dailyCounts.first}'
        : '${dailyCounts.first}–${dailyCounts.last}';
    final learningItem = switch (mode) {
      LearningMode.quiz => 'MCQ',
      LearningMode.flashcards => 'flashcard',
      LearningMode.summary => 'summary portion',
      LearningMode.keyPoints => 'key point',
      null => 'item',
    };
    final intervalInHours = plan.customIntervalUnit == StudyIntervalUnit.hours;
    final interval = intervalInHours
        ? plan.intervalMinutes ~/ 60
        : plan.intervalMinutes;
    final unit = intervalInHours ? 'hour' : 'minute';
    String time(int hour, int minute) => dates.formatTimeOfDay(
      TimeOfDay(hour: hour, minute: minute),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    String date(DateTime value) =>
        '${dates.formatShortMonthDay(value)}, ${dates.formatYear(value)}';
    final period = start == null || end == null
        ? 'Choose a study period'
        : start == end
        ? date(start)
        : '${start.year == end.year ? dates.formatShortMonthDay(start) : date(start)} – ${date(end)}';
    final insufficient = totalItems < plan.requiredLearningSlots;
    final chosenDays = plan.weekdays.toList()..sort();
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colors.primaryLight,
                  borderRadius: AppSpacing.roundedSm,
                ),
                child: Icon(
                  Icons.description_outlined,
                  color: colors.primaryDarkAccent,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tooltip(
                      message: title,
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: type.titleSmall,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      '${_fileType(title)}${mode == null ? '' : ' · ${mode.label}'}',
                      style: type.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onEdit != null)
                PopupMenuButton<int>(
                  tooltip: 'Edit study plan',
                  icon: Icon(
                    Icons.edit_outlined,
                    color: colors.primaryDarkAccent,
                  ),
                  onSelected: onEdit,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0, child: Text('Study material')),
                    PopupMenuItem(value: 1, child: Text('Learning format')),
                    PopupMenuItem(
                      value: 2,
                      child: Text('Study dates and days'),
                    ),
                    PopupMenuItem(value: 3, child: Text('Daily time window')),
                    PopupMenuItem(value: 4, child: Text('Reminder frequency')),
                    PopupMenuItem(value: 5, child: Text('Content settings')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Metric(
                  value: dates.formatDecimal(preview.sessionCount),
                  label: 'Planned reminders',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _Metric(
                  value: dates.formatDecimal(totalItems),
                  label: 'Total learning items',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          _Fact(label: 'Study period', value: period),
          const SizedBox(height: AppSpacing.xxs),
          if (start != null && end != null)
            Text(
              '${plan.totalDays} calendar ${plan.totalDays == 1 ? 'day' : 'days'} · ${preview.validDays} scheduled ${preview.validDays == 1 ? 'day' : 'days'}',
              style: type.bodySmall?.copyWith(color: colors.textSecondary),
            ),
          const SizedBox(height: AppSpacing.sm),
          _Fact(
            label: 'Daily time window',
            value:
                '${time(plan.activeStartHour, plan.activeStartMinute)} – ${time(plan.activeEndHour, plan.activeEndMinute)}',
          ),
          const SizedBox(height: AppSpacing.sm),
          _Fact(
            label: 'Reminders per scheduled day',
            value: '$daily planned · max ${plan.maxNotifications}',
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: colors.primaryLight,
              borderRadius: AppSpacing.roundedSm,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  color: colors.primaryDarkAccent,
                  size: 22,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'First scheduled reminder',
                        style: type.labelSmall?.copyWith(
                          color: colors.primaryDarkAccent,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        slots.isEmpty
                            ? 'No eligible time yet'
                            : '${date(slots.first)} · ${time(slots.first.hour, slots.first.minute)}',
                        style: type.titleSmall?.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (insufficient)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                'More learning slots are needed for the selected material. Edit the schedule or content settings.',
                style: type.bodySmall?.copyWith(color: colors.warning),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          ExpansionTile(
            key: ValueKey(plan.documentId),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: AppSpacing.xs),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            minTileHeight: 48,
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: colors.primaryDarkAccent,
            collapsedIconColor: colors.primaryDarkAccent,
            title: Text('View Schedule Details', style: type.titleSmall),
            children: [
              _Fact(
                label: 'Minimum reminder interval',
                value: interval > 0
                    ? 'At least $interval $unit${interval == 1 ? '' : 's'} apart'
                    : 'Choose an interval',
              ),
              const SizedBox(height: AppSpacing.sm),
              _Fact(
                label: 'Selected weekdays',
                value: chosenDays.isEmpty
                    ? 'None selected'
                    : chosenDays.map((day) => weekdays[day - 1]).join(', '),
              ),
              const SizedBox(height: AppSpacing.sm),
              _Fact(
                label: 'Learning items per reminder',
                value: _quantity(plan.itemsPerSession, learningItem),
              ),
              if (mode == LearningMode.quiz) ...[
                const SizedBox(height: AppSpacing.sm),
                _Fact(label: 'Difficulty', value: plan.quizDifficulty),
                const SizedBox(height: AppSpacing.xs),
                _Fact(label: 'Question type', value: plan.quizQuestionType),
              ],
              if (mode == LearningMode.summary) ...[
                const SizedBox(height: AppSpacing.sm),
                _Fact(label: 'Summary length', value: plan.summaryLength),
              ],
              if (coverageDetails != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text('Learning coverage', style: type.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                coverageDetails!,
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${plan.selectedTopics.length} selected ${plan.selectedTopics.length == 1 ? 'section' : 'sections'}',
                style: type.labelMedium,
              ),
              for (final entry in _sectionNames().entries)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxs),
                  child: Text(
                    entry.value > 1
                        ? '${entry.key} · ${entry.value} sections'
                        : entry.key,
                    style: type.bodySmall,
                  ),
                ),
              if (slots.length > 1) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Learning items may repeat for spaced revision.',
                  style: type.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
              if (slots.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text('Scheduled reminders', style: type.titleSmall),
                for (final entry in preview.slotsByDay.entries)
                  if (entry.value.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(
                        '${date(entry.key)} · ${entry.value.map((slot) => time(slot.hour, slot.minute)).join(', ')}',
                        style: type.bodySmall,
                      ),
                    ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _quantity(int count, String item) =>
      '$count $item${count == 1 ? '' : 's'}';

  String _fileType(String name) {
    final extension = name.contains('.')
        ? name.split('.').last.toLowerCase()
        : '';
    return switch (extension) {
      'pdf' => 'PDF',
      'doc' || 'docx' || 'ppt' || 'pptx' || 'txt' => extension.toUpperCase(),
      _ => 'Document',
    };
  }

  static final _sourceLabel = RegExp(r'^(.+?) · (\d+) — (.+)$', dotAll: true);

  Map<String, int> _sectionNames() {
    final names = <String, int>{};
    for (final topic in plan.selectedTopics) {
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

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: type.headlineMedium?.copyWith(
            color: colors.primaryDarkAccent,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: type.bodySmall?.copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: type.labelSmall?.copyWith(
            color: AppColors.of(context).textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          value,
          style: type.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
