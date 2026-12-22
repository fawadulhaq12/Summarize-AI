import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_schedule_rules.dart';

class StudyScheduleReview extends StatelessWidget {
  const StudyScheduleReview({
    super.key,
    required this.plan,
    required this.preview,
    this.onEdit,
    this.showCapacityWarning = true,
  });

  final StudyPlanModel plan;
  final StudySchedulePreview preview;
  final ValueChanged<int>? onEdit;
  final bool showCapacityWarning;

  static final _extensionPattern = RegExp(
    r'\.(pdf|docx?|pptx?|txt)$',
    caseSensitive: false,
  );
  static final _sourcePattern = RegExp(r'^(.+?) · \d+ — (.*)$', dotAll: true);
  static final _referencePattern = RegExp(
    r'^(Slide|Page)\s+(\d+)\s*:?\s*(.*)$',
    caseSensitive: false,
  );

  String get _fileName =>
      plan.fileName ?? plan.documentTitle ?? 'Study material';
  String get _title => _fileName.replaceFirst(_extensionPattern, '');
  String get _extension =>
      _extensionPattern.firstMatch(_fileName)?.group(1)?.toLowerCase() ?? '';
  String get _fileType =>
      _extension.isEmpty ? 'Document' : _extension.toUpperCase();
  String get _metadata {
    final mode = plan.contentType;
    return mode == null
        ? _fileType
        : '$_fileType · ${mode == LearningMode.keyPoints ? 'Key points' : mode.label}';
  }

  List<String> get _topics => [
    ...plan.availableTopics.where(plan.selectedTopics.contains),
    ...plan.selectedTopics.where(
      (topic) => !plan.availableTopics.contains(topic),
    ),
  ];

  RegExpMatch? _reference(String topic) => _referencePattern.firstMatch(
    _sourcePattern.firstMatch(topic)?.group(1) ?? topic,
  );

  String get _unit => switch (_extension) {
    'ppt' || 'pptx'
        when _topics.any(
          (topic) => _reference(topic)?.group(1)?.toLowerCase() == 'slide',
        ) =>
      'slide',
    'pdf'
        when _topics.any(
          (topic) => _reference(topic)?.group(1)?.toLowerCase() == 'page',
        ) =>
      'page',
    _ => 'section',
  };

  List<String> get _selectedTitles {
    final physicalUnits = <String>{};
    return [
      for (final topic in _topics)
        if (_unit == 'section' ||
            _reference(topic)?.group(1)?.toLowerCase() != _unit ||
            physicalUnits.add(_reference(topic)!.group(2)!))
          _topicTitle(topic),
    ];
  }

  String _topicTitle(String topic) {
    final source = _sourcePattern.firstMatch(topic);
    final heading = source?.group(1) ?? topic;
    final reference = _reference(topic);
    if (reference != null) {
      final title = reference.group(3)!.trim();
      if (title.isNotEmpty) return title;
      final rawExcerpt = source?.group(2)?.trim() ?? '';
      final excerpt =
          _referencePattern.firstMatch(rawExcerpt)?.group(3)?.trim() ??
          rawExcerpt;
      return excerpt.isEmpty ? heading : excerpt;
    }
    if (heading == 'Section') return source?.group(2) ?? heading;
    return heading.replaceFirst(RegExp(r'^Heading:\s*'), '');
  }

  String get _quantity {
    final item = switch (plan.contentType) {
      LearningMode.quiz => 'MCQ',
      LearningMode.flashcards => 'flashcard',
      LearningMode.summary => 'summary',
      LearningMode.keyPoints => 'key point',
      null => 'item',
    };
    final count = plan.itemsPerSession;
    return '$count ${count == 1
        ? item
        : item == 'summary'
        ? 'summaries'
        : '${item}s'}';
  }

  String _date(BuildContext context, DateTime value, {bool full = false}) {
    final dates = MaterialLocalizations.of(context);
    final formatted = dates.formatFullDate(value);
    if (Localizations.localeOf(context).languageCode != 'en') return formatted;
    final weekday = formatted.split(',').first;
    final month = dates.formatShortMonthDay(value).split(' ').first;
    return '${full ? weekday : weekday.substring(0, 3)}, ${dates.formatDecimal(value.day)} $month ${dates.formatYear(value)}';
  }

  String _time(BuildContext context, TimeOfDay value) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
        value,
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );

  String _window(BuildContext context) {
    var start = _time(
      context,
      TimeOfDay(hour: plan.activeStartHour, minute: plan.activeStartMinute),
    );
    final end = _time(
      context,
      TimeOfDay(hour: plan.activeEndHour, minute: plan.activeEndMinute),
    );
    for (final suffix in [' AM', ' PM']) {
      if (start.endsWith(suffix) && end.endsWith(suffix)) {
        start = start.substring(0, start.length - suffix.length);
        break;
      }
    }
    return '$start – $end';
  }

  List<DateTime> get _slots => [...preview.slots]..sort();
  String get _occurrence =>
      plan.notificationsEnabled ? 'reminder' : 'study session';

  void _open(
    BuildContext context,
    String title,
    List<Widget> Function(BuildContext) content,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) {
          final colors = AppColors.of(routeContext);
          return Scaffold(
            backgroundColor: colors.secondaryLight,
            appBar: AppTransparentAppBar(
              title: title,
              onBackPressed: () => Navigator.of(routeContext).pop(),
            ),
            body: SafeArea(
              bottom: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                children: content(routeContext),
              ),
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: AppButton(
                  label: 'Done',
                  wrapLabel: true,
                  backgroundColor: AppColors.primaryDark,
                  textColor: Colors.white,
                  onPressed: () => Navigator.of(routeContext).pop(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _panel(Widget child, {Color? background, bool compact = false}) =>
      AppCard(
        padding: EdgeInsets.symmetric(horizontal: compact ? 13 : 16),
        borderRadius: BorderRadius.circular(compact ? 15 : 17),
        backgroundColor: background,
        borderColor: background,
        boxShadow: const [],
        child: child,
      );

  Widget _intro(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle, {
    bool compact = false,
  }) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 12 : 16),
      child: Row(
        children: [
          Container(
            width: compact ? 36 : 44,
            height: compact ? 36 : 44,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppSpacing.roundedSm,
            ),
            child: Icon(
              icon,
              color: colors.primaryAccent,
              size: compact ? 19 : 23,
            ),
          ),
          SizedBox(width: compact ? 11 : AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: compact
                      ? type.titleSmall?.copyWith(fontSize: 13)
                      : type.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: compact ? type.bodySmall : type.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData get _documentIcon => switch (_extension) {
    'ppt' || 'pptx' => Icons.co_present_outlined,
    _ => Icons.description_outlined,
  };

  Widget _sectionHeading(BuildContext context, String title) => Text(
    title,
    style: AppTypography.of(
      context,
    ).titleLarge?.copyWith(fontWeight: FontWeight.w800),
  );

  Widget _link(
    BuildContext context,
    String label,
    VoidCallback action, {
    IconData? icon,
  }) {
    final colors = AppColors.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: icon == null ? 44 : 48,
      visualDensity: VisualDensity.compact,
      minLeadingWidth: 36,
      horizontalTitleGap: 11,
      leading: icon == null
          ? null
          : SizedBox(
              width: 36,
              child: Icon(icon, color: colors.primaryAccent, size: 16),
            ),
      title: Text(
        label,
        style: AppTypography.of(context).labelLarge?.copyWith(
          color: colors.primaryDarkAccent,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: 16,
        color: colors.primaryAccent,
      ),
      onTap: action,
    );
  }

  void _showSelected(BuildContext context, List<String> titles) {
    final unit = titles.length == 1 ? _unit : '${_unit}s';
    final pageTitle = 'Selected ${_unit}s';
    _open(
      context,
      pageTitle,
      (pageContext) => [
        _panel(
          _intro(pageContext, _documentIcon, _title, _metadata),
          background: AppColors.of(pageContext).primaryTint,
        ),
        const SizedBox(height: AppSpacing.lg),
        _sectionHeading(pageContext, '${titles.length} selected $unit'),
        const SizedBox(height: AppSpacing.sm),
        _panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, title) in titles.indexed) ...[
                if (index > 0) const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${index + 1}'.padLeft(2, '0'),
                        style: AppTypography.of(pageContext).labelMedium
                            ?.copyWith(
                              color: AppColors.of(
                                pageContext,
                              ).primaryDarkAccent,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          title,
                          style: AppTypography.of(
                            pageContext,
                          ).bodyLarge?.copyWith(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (titles.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No material selected.'),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _showReminders(BuildContext context, List<DateTime> slots) {
    final groups = <DateTime, List<DateTime>>{};
    for (final stamp in slots) {
      groups.putIfAbsent(DateUtils.dateOnly(stamp), () => []).add(stamp);
    }
    _open(
      context,
      plan.notificationsEnabled ? 'Reminder times' : 'Study session times',
      (pageContext) => [
        _panel(
          _intro(
            pageContext,
            Icons.calendar_today_outlined,
            groups.isEmpty
                ? 'No scheduled times'
                : groups.length == 1
                ? _date(pageContext, groups.keys.first, full: true)
                : '${_date(pageContext, groups.keys.first)} – ${_date(pageContext, groups.keys.last)}',
            '$_quantity per $_occurrence',
          ),
          background: AppColors.of(pageContext).primaryTint,
        ),
        const SizedBox(height: AppSpacing.lg),
        _sectionHeading(
          pageContext,
          '${slots.length} $_occurrence${slots.length == 1 ? '' : 's'}',
        ),
        for (final group in groups.entries) ...[
          if (groups.length > 1) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _date(pageContext, group.key, full: true),
              style: AppTypography.of(pageContext).titleSmall,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          _panel(
            Column(
              children: [
                for (final (index, stamp) in group.value.indexed)
                  _TimelineEntry(
                    time: _time(pageContext, TimeOfDay.fromDateTime(stamp)),
                    marker: stamp == slots.first && stamp == slots.last
                        ? 'First and last'
                        : stamp == slots.first
                        ? 'First'
                        : stamp == slots.last
                        ? 'Last'
                        : null,
                    hasPrevious: index > 0,
                    hasNext: index < group.value.length - 1,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final start = plan.effectiveStartDate;
    final end = plan.effectiveEndDate;
    final slots = _slots;
    final selected = _selectedTitles;
    final issue = showCapacityWarning
        ? plan.capacityError(preview.sessionCount)
        : null;
    final period = start == null || end == null
        ? 'Choose a study period'
        : start == end
        ? _date(context, start)
        : '${_date(context, start)} – ${_date(context, end)}';
    final first = slots.firstOrNull;
    final firstLabel = first == null
        ? 'No upcoming time'
        : DateUtils.isSameDay(start, first)
        ? _time(context, TimeOfDay.fromDateTime(first))
        : '${_date(context, first)} · ${_time(context, TimeOfDay.fromDateTime(first))}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panel(
          Column(
            children: [
              _intro(context, _documentIcon, _title, _metadata, compact: true),
              const Divider(height: 1),
              _link(
                context,
                '${selected.length} selected $_unit${selected.length == 1 ? '' : 's'}',
                () => _showSelected(context, selected),
                icon: Icons.format_list_bulleted,
              ),
            ],
          ),
          background: colors.primaryTint,
          compact: true,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                'Schedule',
                style: AppTypography.of(context).titleMedium,
              ),
            ),
            if (onEdit != null)
              PopupMenuButton<int>(
                tooltip: 'Edit study plan',
                onSelected: onEdit,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 0, child: Text('Study material')),
                  PopupMenuItem(value: 1, child: Text('Learning format')),
                  PopupMenuItem(value: 2, child: Text('Study dates and days')),
                  PopupMenuItem(value: 3, child: Text('Daily time window')),
                  PopupMenuItem(value: 4, child: Text('Reminder frequency')),
                  PopupMenuItem(value: 5, child: Text('Content settings')),
                ],
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        size: 14,
                        color: colors.primaryAccent,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        'Edit',
                        style: AppTypography.of(context).labelMedium?.copyWith(
                          color: colors.primaryDarkAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        _panel(
          Column(
            children: [
              _Fact(
                icon: Icons.calendar_today_outlined,
                label: 'Date',
                value: period,
              ),
              _Fact(
                icon: Icons.schedule_outlined,
                label: 'Study window',
                value: _window(context),
              ),
              _Fact(
                icon: Icons.format_list_bulleted,
                label: plan.notificationsEnabled
                    ? 'Per reminder'
                    : 'Per session',
                value: _quantity,
              ),
              _Fact(
                icon: Icons.notifications_none_outlined,
                label: plan.notificationsEnabled
                    ? 'First reminder'
                    : 'First session',
                value: firstLabel,
                accent: true,
              ),
              _link(
                context,
                'View all ${slots.length} $_occurrence${slots.length == 1 ? '' : 's'}',
                () => _showReminders(context, slots),
              ),
            ],
          ),
          compact: true,
        ),
        if (issue != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              issue,
              style: AppTypography.of(
                context,
              ).bodySmall?.copyWith(color: colors.error),
            ),
          ),
      ],
    );
  }
}

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.time,
    required this.marker,
    required this.hasPrevious,
    required this.hasNext,
  });
  final String time;
  final String? marker;
  final bool hasPrevious;
  final bool hasNext;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 23,
            child: Column(
              children: [
                Expanded(
                  child: ColoredBox(
                    color: hasPrevious ? colors.border : Colors.transparent,
                    child: const SizedBox(width: 2),
                  ),
                ),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: marker == null
                        ? Color.alphaBlend(
                            colors.primaryAccent.withValues(alpha: 0.45),
                            colors.surface,
                          )
                        : colors.primaryAccent,
                  ),
                ),
                Expanded(
                  child: ColoredBox(
                    color: hasNext ? colors.border : Colors.transparent,
                    child: const SizedBox(width: 2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                border: hasNext
                    ? Border(bottom: BorderSide(color: colors.border))
                    : null,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      time,
                      style: type.bodyLarge?.copyWith(
                        fontWeight: marker == null
                            ? FontWeight.w400
                            : FontWeight.w700,
                        color: marker == null
                            ? colors.textPrimary
                            : colors.primaryDarkAccent,
                      ),
                    ),
                  ),
                  if (marker case final label?)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.primaryLight,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: type.labelMedium?.copyWith(
                            color: colors.primaryDarkAccent,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.label,
    required this.value,
    this.accent = false,
  });
  final IconData icon;
  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    final colors = AppColors.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 41),
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: colors.primaryAccent),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: type.bodySmall)),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: type.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: accent ? colors.primaryDarkAccent : colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
