import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, outline, text }

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final AppButtonVariant variant;
  final IconData? icon;
  final Widget? leading;
  final double? width;
  final double height;
  final bool wrapLabel;
  final Color? backgroundColor;
  final Color? textColor;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.leading,
    this.width,
    this.height = 52.0,
    this.wrapLabel = false,
    this.backgroundColor,
    this.textColor,
  });

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.leading,
    this.width,
    this.height = 52.0,
    this.backgroundColor,
    this.textColor,
  }) : variant = AppButtonVariant.secondary,
       wrapLabel = false;

  const AppButton.outline({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.leading,
    this.width,
    this.height = 52.0,
    this.wrapLabel = false,
    this.backgroundColor,
    this.textColor,
  }) : variant = AppButtonVariant.outline;

  const AppButton.text({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.leading,
    this.width,
    this.height = 44.0,
    this.backgroundColor,
    this.textColor,
  }) : variant = AppButtonVariant.text,
       wrapLabel = false;

  @override
  Widget build(BuildContext context) {
    if (variant == AppButtonVariant.text) {
      return TextButton(
        onPressed: isLoading ? null : onPressed,
        style: TextButton.styleFrom(
          foregroundColor: textColor ?? AppColors.of(context).primaryAccent,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
        ),
        child: isLoading
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.of(context).primaryAccent,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  if (icon != null) ...[
                    Icon(icon, size: 18),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  Text(
                    label,
                    style: AppTypography.of(context).titleSmall!.copyWith(
                      color: textColor ?? AppColors.of(context).primaryAccent,
                    ),
                  ),
                ],
              ),
      );
    }

    if (variant == AppButtonVariant.outline) {
      final button = OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppColors.of(context).surface,
          foregroundColor: textColor ?? AppColors.of(context).textPrimary,
          side: BorderSide(color: AppColors.of(context).border, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: AppSpacing.roundedMd),
          padding: _contentPadding,
          minimumSize: Size.zero,
        ),
        child: _buildChild(textColor ?? AppColors.of(context).textPrimary),
      );
      return _sizeButton(button);
    }

    // Primary & Secondary
    final isPrimary = variant == AppButtonVariant.primary;
    final bg =
        backgroundColor ??
        (isPrimary ? AppColors.primary : AppColors.of(context).secondaryLight);
    final fg =
        textColor ??
        (isPrimary ? AppColors.textLight : AppColors.of(context).primaryAccent);

    return _sizeButton(
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppSpacing.roundedMd,
          boxShadow: isPrimary && onPressed != null
              ? AppSpacing.buttonShadow
              : null,
        ),
        child: ElevatedButton(
          onPressed: isLoading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            disabledBackgroundColor: bg.withValues(alpha: 0.6),
            disabledForegroundColor: fg.withValues(alpha: 0.6),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: AppSpacing.roundedMd),
            padding: _contentPadding,
            minimumSize: Size.zero,
          ),
          child: _buildChild(fg),
        ),
      ),
    );
  }

  EdgeInsets get _contentPadding => EdgeInsets.symmetric(
    horizontal: wrapLabel ? AppSpacing.xs : AppSpacing.lg,
    vertical: AppSpacing.sm,
  );

  Widget _sizeButton(Widget button) => SizedBox(
    width: width ?? double.infinity,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: button,
    ),
  );

  Widget _buildChild(Color fgColor) {
    if (isLoading) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: fgColor),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              label,
              style: AppTypography.titleMedium.copyWith(
                color: fgColor,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (leading != null) ...[
          leading!,
          const SizedBox(width: AppSpacing.xs),
        ],
        if (icon != null) ...[
          Icon(icon, size: 20, color: fgColor),
          const SizedBox(width: AppSpacing.xs),
        ],
        Flexible(
          child: Text(
            label,
            style: AppTypography.titleMedium.copyWith(
              color: fgColor,
              fontWeight: FontWeight.w600,
            ),
            maxLines: wrapLabel ? null : 1,
            overflow: wrapLabel ? TextOverflow.visible : TextOverflow.ellipsis,
            textAlign: wrapLabel ? TextAlign.center : null,
          ),
        ),
      ],
    );
  }
}
