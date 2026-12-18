import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class StudyScheduleNumberField extends StatefulWidget {
  const StudyScheduleNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.style,
    this.compact = false,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final TextStyle style;
  final bool compact;

  @override
  State<StudyScheduleNumberField> createState() =>
      _StudyScheduleNumberFieldState();
}

class _StudyScheduleNumberFieldState extends State<StudyScheduleNumberField> {
  static final _digits = RegExp(r'^[0-9]*$');
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(covariant StudyScheduleNumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.value) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: TextField(
      controller: _controller,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      selectAllOnFocus: true,
      textAlign: widget.compact ? TextAlign.center : TextAlign.start,
      style: widget.style,
      inputFormatters: [
        TextInputFormatter.withFunction(
          (old, next) => _digits.hasMatch(next.text) ? next : old,
        ),
      ],
      onChanged: widget.onChanged,
      decoration: widget.compact
          ? const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
            )
          : InputDecoration(labelText: widget.label),
    ),
  );
}
