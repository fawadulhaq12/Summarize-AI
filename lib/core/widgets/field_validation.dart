import 'package:flutter/material.dart';

/// Complements a Form using [AutovalidateMode.onUnfocus] with live correction.
class FieldValidation extends StatefulWidget {
  const FieldValidation({
    super.key,
    required this.validator,
    required this.builder,
    this.onChanged,
    this.revalidateWhen,
  });

  final FormFieldValidator<String> validator;
  final ValueChanged<String>? onChanged;
  final TextEditingController? revalidateWhen;
  final Widget Function(
    Key key,
    FormFieldValidator<String> validator,
    ValueChanged<String> onChanged,
  )
  builder;

  @override
  State<FieldValidation> createState() => _FieldValidationState();
}

class _FieldValidationState extends State<FieldValidation> {
  final _fieldKey = GlobalKey<FormFieldState<String>>();
  bool _hasValidated = false;
  bool _hasShownError = false;
  String? _previousDependencyText;

  @override
  void initState() {
    super.initState();
    _attachDependency();
  }

  @override
  void didUpdateWidget(FieldValidation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revalidateWhen != widget.revalidateWhen) {
      oldWidget.revalidateWhen?.removeListener(_dependencyChanged);
      _attachDependency();
    }
  }

  void _attachDependency() {
    _previousDependencyText = widget.revalidateWhen?.text;
    widget.revalidateWhen?.addListener(_dependencyChanged);
  }

  void _dependencyChanged() {
    final text = widget.revalidateWhen?.text;
    if (_previousDependencyText == text) return;
    _previousDependencyText = text;
    if (_hasValidated) _fieldKey.currentState?.validate();
  }

  String? _validate(String? value) {
    _hasValidated = true;
    final error = widget.validator(value);
    if (error != null) _hasShownError = true;
    return error;
  }

  void _onChanged(String value) {
    if (_hasShownError) _fieldKey.currentState?.validate();
    widget.onChanged?.call(value);
  }

  @override
  void dispose() {
    widget.revalidateWhen?.removeListener(_dependencyChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(_fieldKey, _validate, _onChanged);
}
