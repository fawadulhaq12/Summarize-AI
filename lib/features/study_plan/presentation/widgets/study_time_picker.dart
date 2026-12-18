import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_schedule_rules.dart';
import '../providers/study_schedule_clock.dart';

class StudyTimePicker extends ConsumerStatefulWidget {
  const StudyTimePicker({
    super.key,
    required this.plan,
    required this.isStart,
    required this.initialTime,
  });

  final StudyPlanModel plan;
  final bool isStart;
  final TimeOfDay initialTime;

  @override
  ConsumerState<StudyTimePicker> createState() => _StudyTimePickerState();
}

class _StudyTimePickerState extends ConsumerState<StudyTimePicker> {
  late int _hour = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;
  late final _hours = ScrollController(initialScrollOffset: _hour * 48);
  late final _minutes = ScrollController(initialScrollOffset: _minute * 48);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  Widget _options({
    required ScrollController controller,
    required int count,
    required int selected,
    required String unit,
    required String Function(int) label,
    required bool Function(int) enabled,
    required ValueChanged<int> onSelected,
  }) => Expanded(
    child: Column(
      children: [
        Text(unit),
        SizedBox(
          height: 216,
          child: ListView.builder(
            key: ValueKey('study-time-$unit'),
            controller: controller,
            itemExtent: 48,
            itemCount: count,
            itemBuilder: (_, option) => TextButton(
              key: ValueKey('study-$unit-$option'),
              onPressed: enabled(option) ? () => onSelected(option) : null,
              style: option == selected && enabled(option)
                  ? TextButton.styleFrom(
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                      foregroundColor: Theme.of(
                        context,
                      ).colorScheme.onPrimaryContainer,
                    )
                  : null,
              child: Text(label(option)),
            ),
          ),
        ),
      ],
    ),
  );

  StudyScheduleRules _rules() => StudyScheduleRules(
    ref.read(studyClockProvider)(),
    ref.read(studyScheduleLeadProvider),
  );

  @override
  Widget build(BuildContext context) {
    ref.watch(studyScheduleTickProvider);
    final rules = _rules();
    bool allows(int hour, int minute) => rules.allowsTime(
      widget.plan,
      hour * 60 + minute,
      isStart: widget.isStart,
    );
    final valid = allows(_hour, _minute);
    final labels = MaterialLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.isStart ? 'Choose start time' : 'Choose end time'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _options(
                  controller: _hours,
                  count: 24,
                  selected: _hour,
                  unit: 'Hour',
                  label: (hour) =>
                      labels.formatTimeOfDay(TimeOfDay(hour: hour, minute: 0)),
                  enabled: (hour) => Iterable<int>.generate(
                    60,
                  ).any((minute) => allows(hour, minute)),
                  onSelected: (hour) => setState(() => _hour = hour),
                ),
                const SizedBox(width: 16),
                _options(
                  controller: _minutes,
                  count: 60,
                  selected: _minute,
                  unit: 'Minute',
                  label: (minute) => minute.toString().padLeft(2, '0'),
                  enabled: (minute) => allows(_hour, minute),
                  onSelected: (minute) => setState(() => _minute = minute),
                ),
              ],
            ),
            if (!valid) const Text('Choose an available hour and minute.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: valid
              ? () {
                  if (_rules().allowsTime(
                    widget.plan,
                    _hour * 60 + _minute,
                    isStart: widget.isStart,
                  )) {
                    Navigator.of(
                      context,
                    ).pop(TimeOfDay(hour: _hour, minute: _minute));
                  } else {
                    setState(() {});
                  }
                }
              : null,
          child: const Text('OK'),
        ),
      ],
    );
  }
}
