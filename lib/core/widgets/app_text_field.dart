import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';
import 'field_validation.dart';

class AppTextField extends StatefulWidget {
  final String? label;
  final String? hint;
  final TextEditingController? controller;
  final String? initialValue;
  final bool isPassword;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onChanged;
  final void Function(String)? onFieldSubmitted;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final bool enabled;
  final int maxLines;
  final bool autofocus;
  final FocusNode? focusNode;
  final TextEditingController? revalidateWhen;

  const AppTextField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.initialValue,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.prefixIcon,
    this.suffixIcon,
    this.enabled = true,
    this.maxLines = 1,
    this.autofocus = false,
    this.focusNode,
    this.revalidateWhen,
  });

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _obscureText;

  @override
  void initState() {
    super.initState();
    _obscureText = widget.isPassword;
  }

  @override
  Widget build(BuildContext context) {
    final validator = widget.validator;
    final field =
        validator != null &&
            Form.maybeOf(context)?.widget.autovalidateMode ==
                AutovalidateMode.onUnfocus
        ? FieldValidation(
            validator: validator,
            onChanged: widget.onChanged,
            revalidateWhen: widget.revalidateWhen,
            builder: _buildField,
          )
        : _buildField(null, validator, widget.onChanged);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: AppTypography.of(context).titleSmall!.copyWith(
              color: AppColors.of(context).textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
        field,
      ],
    );
  }

  Widget _buildField(
    Key? key,
    FormFieldValidator<String>? validator,
    ValueChanged<String>? onChanged,
  ) => TextFormField(
    key: key,
    controller: widget.controller,
    initialValue: widget.initialValue,
    obscureText: widget.isPassword ? _obscureText : false,
    keyboardType: widget.keyboardType,
    textInputAction: widget.textInputAction,
    validator: validator,
    onChanged: onChanged,
    onFieldSubmitted: widget.onFieldSubmitted,
    enabled: widget.enabled,
    maxLines: widget.maxLines,
    autofocus: widget.autofocus,
    focusNode: widget.focusNode,
    style: AppTypography.of(
      context,
    ).bodyLarge!.copyWith(color: AppColors.of(context).textPrimary),
    decoration: InputDecoration(
      hintText: widget.hint,
      errorMaxLines: 3,
      hintStyle: AppTypography.of(
        context,
      ).bodyMedium!.copyWith(color: AppColors.of(context).textTertiary),
      prefixIcon: widget.prefixIcon != null
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: widget.prefixIcon,
            )
          : null,
      prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      suffixIcon: widget.isPassword
          ? IconButton(
              icon: Icon(
                _obscureText
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: AppColors.of(context).textSecondary,
                size: 20,
              ),
              onPressed: () {
                setState(() {
                  _obscureText = !_obscureText;
                });
              },
            )
          : widget.suffixIcon != null
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: widget.suffixIcon,
            )
          : null,
      suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    ),
  );
}
