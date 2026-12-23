import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_feedback.dart';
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
  late int _hourIndex = (widget.initialTime.hour + 11) % 12;
  late int _minute = widget.initialTime.minute;
  late bool _isPm = widget.initialTime.period == DayPeriod.pm;
  late final _hours = FixedExtentScrollController(initialItem: _hourIndex);
  late final _minutes = FixedExtentScrollController(initialItem: _minute);

  int get _hour => (_hourIndex + 1) % 12 + (_isPm ? 12 : 0);

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  String? _selectionError() =>
      StudyScheduleRules(
        ref.read(studyClockProvider)(),
      ).timeSelectionError(
        widget.plan,
        _hour * 60 + _minute,
        isStart: widget.isStart,
      );

  Widget _wheel({
    required String unit,
    required FixedExtentScrollController controller,
    required int count,
    required int selected,
    required String Function(int) label,
    required bool Function(int) available,
    required ValueChanged<int> onChanged,
    required double extent,
  }) {
    final colors = AppColors.of(context);
    return Expanded(
      child: Semantics(
        label: unit,
        child: CupertinoPicker(
          key: ValueKey('study-time-$unit'),
          scrollController: controller,
          itemExtent: extent,
          diameterRatio: 5,
          squeeze: 1,
          looping: true,
          selectionOverlay: null,
          onSelectedItemChanged: onChanged,
          children: [
            for (var index = 0; index < count; index++)
              Semantics(
                enabled: available(index),
                child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: !available(index) ? null : () {
                  final current = controller.selectedItem;
                  var delta = (index - current) % count;
                  if (delta > count ~/ 2) delta -= count;
                  controller.animateToItem(
                    current + delta,
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                  );
                },
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label(index),
                      style: AppTypography.of(context).titleLarge!.copyWith(
                        fontSize: selected == index ? 29 : 22,
                        fontWeight: selected == index
                            ? FontWeight.w800
                            : FontWeight.w400,
                        color: !available(index)
                            ? Theme.of(context).disabledColor
                            : selected == index
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              )),
          ],
        ),
      ),
    );
  }

  Widget _periodOptions(double extent, bool Function(bool) available) {
    final colors = AppColors.of(context);
    final style = AppTypography.of(
      context,
    ).titleMedium!.copyWith(fontWeight: FontWeight.w800);
    return Container(
      width: 79,
      decoration: BoxDecoration(
        border: Border.all(color: colors.outline(const Color(0xFFADB999))),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        children: [
          for (final pm in [false, true])
            Semantics(
              enabled: available(pm),
              selected: pm == _isPm,
              child: SizedBox(
                height: extent,
                width: double.infinity,
                child: TextButton(
                  onPressed: available(pm) ? () => setState(() => _isPm = pm) : null,
                  style: TextButton.styleFrom(
                    backgroundColor: pm == _isPm
                        ? AppColors.studyWizardPrimary
                        : null,
                    foregroundColor: pm == _isPm
                        ? Colors.white
                        : colors.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: style,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(pm ? 'PM' : 'AM'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(studyScheduleTickProvider);
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final extent = MediaQuery.textScalerOf(
      context,
    ).scale(34).clamp(41.0, 60.0).toDouble();
    final error = _selectionError();
    final rules = StudyScheduleRules(ref.read(studyClockProvider)());
    bool available(int hour, int minute) => rules.allowsPickerTime(
      widget.plan, hour * 60 + minute, isStart: widget.isStart,
    );
    bool hourAvailable(int index, bool pm) {
      final hour = (index + 1) % 12 + (pm ? 12 : 0);
      for (var minute = 0; minute < 60; minute++) {
        if (available(hour, minute)) return true;
      }
      return false;
    }
    final labelStyle = type.labelMedium!.copyWith(
      color: colors.textSecondary,
      fontWeight: FontWeight.w700,
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 52,
                height: 5,
                decoration: BoxDecoration(
                  color: colors.outline(const Color(0xFFAAAAAA)),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                const SizedBox(width: 44),
                Expanded(
                  child: Text(
                    widget.isStart ? 'Set start time' : 'Set end time',
                    textAlign: TextAlign.center,
                    style: type.titleLarge!.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close time picker',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Hour',
                          textAlign: TextAlign.center,
                          style: labelStyle,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Text(
                          'Minute',
                          textAlign: TextAlign.center,
                          style: labelStyle,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 95),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: extent * 3,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          height: extent,
                          decoration: BoxDecoration(
                            color: colors.tintedSurface(
                              const Color(0xFFE6EFD5),
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        Row(
                          children: [
                            _wheel(
                              unit: 'Hour',
                              controller: _hours,
                              count: 12,
                              selected: _hourIndex,
                              label: (index) => '${index + 1}',
                              available: (index) => hourAvailable(index, _isPm),
                              onChanged: (index) =>
                                  setState(() => _hourIndex = index),
                              extent: extent,
                            ),
                            SizedBox(
                              width: 18,
                              child: Text(
                                ':',
                                textAlign: TextAlign.center,
                                style: type.titleLarge!.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            _wheel(
                              unit: 'Minute',
                              controller: _minutes,
                              count: 60,
                              selected: _minute,
                              label: (index) =>
                                  index.toString().padLeft(2, '0'),
                              available: (index) => available(_hour, index),
                              onChanged: (index) =>
                                  setState(() => _minute = index),
                              extent: extent,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                _periodOptions(extent, (pm) => List.generate(12, (index) => index).any((index) => hourAvailable(index, pm))),
              ],
            ),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    feedbackMessage(error),
                    style: type.bodySmall!.copyWith(
                      color: FeedbackTone.error.foreground(context),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: error != null
                  ? null
                  : () {
                      if (_selectionError() != null) {
                        setState(() {});
                        return;
                      }
                      Navigator.pop(
                        context,
                        TimeOfDay(hour: _hour, minute: _minute),
                      );
                    },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.studyWizardPrimary,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
                textStyle: type.titleMedium!.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('Set time'),
            ),
          ],
        ),
      ),
    );
  }
}
