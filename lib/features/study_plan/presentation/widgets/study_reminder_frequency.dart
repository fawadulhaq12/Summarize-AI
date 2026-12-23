import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/app_button.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_schedule_rules.dart';
import '../providers/study_plan_provider.dart';
import 'study_schedule_number_field.dart';

class StudyReminderFrequency extends StatelessWidget {
  const StudyReminderFrequency({
    super.key,
    required this.plan,
    required this.preview,
    required this.notifier,
    required this.adjustSchedule,
    required this.contentSettings,
    required this.formatDate,
  });

  final StudyPlanModel plan;
  final StudySchedulePreview preview;
  final StudyPlanSetupNotifier notifier;
  final VoidCallback adjustSchedule;
  final VoidCallback contentSettings;
  final String Function(DateTime) formatDate;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final accent = colors.foreground(AppColors.studyWizardPrimary);
    final type = Theme.of(context).textTheme;
    final heading = type.titleMedium!.copyWith(fontWeight: FontWeight.w800);
    final secondary = type.bodyMedium!.copyWith(color: colors.textSecondary);
    final border = colors.outline(const Color(0xFFCDCEC4));
    final custom = plan.customIntervalUnit != null;
    final count = plan.maxNotifications;
    final total = preview.sessionCount;
    final days = preview.validDays;
    final first = total == 0 ? null : preview.slots.first;
    final needed =
        (plan.requiredLearningSlots + plan.itemsPerSession - 1) ~/
        plan.itemsPerSession;
    final capacityIssue = preview.error == null
        ? plan.capacityError(total)
        : null;
    final confirm = capacityIssue == null && preview.needsConfirmation(plan);
    final firstLabel = first == null
        ? '—'
        : '${formatDate(first)} · ${TimeOfDay.fromDateTime(first).format(context)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Step 5 of 7',
          style: type.labelLarge!.copyWith(
            color: accent,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Reminder frequency',
          style: type.headlineSmall!.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 24),
        Text('Reminder interval', style: heading),
        const SizedBox(height: 3),
        Text('Minimum time between reminders', style: secondary),
        const SizedBox(height: 14),
        Material(
          color: colors.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, minutes)
                    in StudyScheduleRules.intervalOptions.indexed) ...[
                  if (index > 0)
                    VerticalDivider(width: 1, thickness: 1, color: border),
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: !custom && plan.intervalMinutes == minutes,
                      child: Ink(
                        color: !custom && plan.intervalMinutes == minutes
                            ? AppColors.studyWizardPrimary
                            : null,
                        child: InkWell(
                          onTap: () => notifier.setIntervalMinutes(minutes),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                                vertical: 8,
                              ),
                              child: Center(
                                child: Text(
                                  minutes == 60 ? '1 hour' : '$minutes min',
                                  textAlign: TextAlign.center,
                                  style: type.labelLarge!.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color:
                                        !custom &&
                                            plan.intervalMinutes == minutes
                                        ? Colors.white
                                        : colors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          button: true,
          selected: custom,
          child: Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(
                color: custom ? accent : border,
                width: custom ? 1.4 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _pickInterval(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Custom interval',
                            style: secondary.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (custom && plan.intervalMinutes > 0)
                            Text(
                              _intervalLabel(plan),
                              style: heading.copyWith(fontSize: 20),
                            ),
                        ],
                      ),
                    ),
                    Icon(Icons.schedule_rounded, color: accent),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Maximum reminders per day', style: heading),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: _panel(colors.surface, border),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: IconButton(
                  tooltip: 'Decrease daily reminders',
                  color: accent,
                  onPressed: count > 1
                      ? () => notifier.setMaxNotifications(count - 1)
                      : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
              ),
              const SizedBox(height: 28, child: VerticalDivider(width: 1)),
              Expanded(
                flex: 3,
                child: StudyScheduleNumberField(
                  key: const ValueKey('daily-notification-count'),
                  label: 'Maximum reminders per day',
                  value: plan.notificationCountText,
                  onChanged: notifier.setNotificationCountInput,
                  style: heading.copyWith(fontSize: 24),
                  compact: true,
                ),
              ),
              const SizedBox(height: 28, child: VerticalDivider(width: 1)),
              Expanded(
                flex: 2,
                child: IconButton(
                  tooltip: 'Increase daily reminders',
                  color: accent,
                  onPressed:
                      count > 0 && count < StudyPlanModel.maxDailyNotifications
                      ? () => notifier.setMaxNotifications(count + 1)
                      : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ),
            ],
          ),
        ),
        if (preview.error case final error?) ...[
          const SizedBox(height: 8),
          Text(error, style: secondary.copyWith(color: colors.error)),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: _panel(
            colors.tintedSurface(const Color(0xFFF9FAF4)),
            colors.outline(const Color(0xFFE0E2D8)),
          ),
          child: Column(
            children: [
              _stat(
                '$total planned reminder${total == 1 ? '' : 's'}',
                '$days study day${days == 1 ? '' : 's'}',
                heading,
                secondary,
                labelFlex: 3,
              ),
              Divider(color: border),
              _stat(
                'First reminder',
                firstLabel,
                heading.copyWith(fontWeight: FontWeight.w700),
                heading.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        if (capacityIssue != null || confirm) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
            decoration: _panel(
              colors.tintedSurface(const Color(0xFFFAF2DF)),
              colors.outline(const Color(0xFFE9BE82)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: colors.foreground(const Color(0xFFB96A08)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            capacityIssue != null
                                ? 'Coverage may be limited'
                                : 'Fewer reminders fit',
                            style: heading,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            capacityIssue == null
                                ? 'Confirm the $total reminders that fit, or adjust your schedule.'
                                : total < needed &&
                                      (plan.estimatedDistinctItems ?? plan.itemsPerSession) >= plan.itemsPerSession
                                ? 'Your material needs about $needed reminder${needed == 1 ? '' : 's'}.'
                                : capacityIssue,
                            style: type.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Divider(color: border),
                if (confirm) ...[
                  AppButton.outline(
                    label:
                        'Confirm $total ${total == 1 ? 'session' : 'sessions'}',
                    wrapLabel: true,
                    onPressed: () =>
                        notifier.confirmAvailableSessions(preview.timestamps),
                  ),
                  const SizedBox(height: 8),
                ] else
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: accent,
                              textStyle: type.labelLarge!.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: adjustSchedule,
                            child: const Text(
                              'Adjust schedule',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          indent: 6,
                          endIndent: 6,
                          color: border,
                        ),
                        Expanded(
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: accent,
                              textStyle: type.labelLarge!.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: contentSettings,
                            child: const Text(
                              'Content settings',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  BoxDecoration _panel(Color surface, Color border) => BoxDecoration(
    color: surface,
    border: Border.all(color: border),
    borderRadius: BorderRadius.circular(10),
  );

  Widget _stat(
    String label,
    String value,
    TextStyle labelStyle,
    TextStyle valueStyle, {
    int labelFlex = 2,
  }) => Row(
    children: [
      Expanded(
        flex: labelFlex,
        child: Text(label, style: labelStyle),
      ),
      const SizedBox(width: 8),
      Flexible(
        flex: 2,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: Text(value, textAlign: TextAlign.end, style: valueStyle),
        ),
      ),
    ],
  );

  String _intervalLabel(StudyPlanModel plan) {
    final hours = plan.customIntervalUnit == StudyIntervalUnit.hours;
    final amount = hours ? plan.intervalMinutes ~/ 60 : plan.intervalMinutes;
    return '$amount ${hours ? 'hour' : 'minute'}${amount == 1 ? '' : 's'}';
  }

  Future<void> _pickInterval(BuildContext context) async {
    var unit = plan.customIntervalUnit ?? StudyIntervalUnit.minutes;
    var input = plan.customIntervalUnit == null
        ? '1'
        : plan.customIntervalInput;
    var edited = false;
    final result = await showModalBottomSheet<(StudyIntervalUnit, String)>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final max = StudyPlanModel.maxIntervalMinutes ~/ unit.minutesPerUnit;
          final amount = int.tryParse(input);
          final valid = amount != null && amount >= 1 && amount <= max;
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                0,
                20,
                20 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Custom interval',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  StudyScheduleNumberField(
                    key: const ValueKey('custom-interval-input'),
                    label: 'Interval',
                    value: input,
                    onChanged: (value) => setSheetState(() {
                      input = value;
                      edited = true;
                    }),
                    style: Theme.of(context).textTheme.bodyLarge!,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<StudyIntervalUnit>(
                    key: const ValueKey('custom-interval-unit'),
                    initialValue: unit,
                    decoration: const InputDecoration(labelText: 'Unit'),
                    items: [
                      for (final option in StudyIntervalUnit.values)
                        DropdownMenuItem(
                          value: option,
                          child: Text(option.label),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setSheetState(() {
                          unit = value;
                          edited = true;
                        });
                      }
                    },
                  ),
                  if (edited && !valid) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Enter 1 to $max ${unit.label.toLowerCase()}.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: valid
                        ? () => Navigator.pop(sheetContext, (unit, input))
                        : null,
                    child: const Text('Set interval'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (context.mounted && result != null) {
      notifier.setCustomInterval(result.$1, result.$2);
    }
  }
}
