import 'package:flutter/material.dart';
import '../../app/router/route_names.dart';
import '../../app/theme/app_typography.dart';
import 'app_back_button.dart';

/// A genuinely transparent custom app bar using forceMaterialTransparency: true.
/// Renders with zero background, zero shadow, zero surface tint, a centered title, and a back arrow on the left.
class AppTransparentAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onBackPressed;
  final String fallbackRouteName;
  final Map<String, String>? fallbackPathParameters;
  final Color? iconColor;
  final Color? titleColor;
  final TextStyle? titleTextStyle;
  final Widget? leading;
  final bool showBackButton;
  final Widget? trailing;
  final List<Widget>? actions;

  const AppTransparentAppBar({
    super.key,
    required this.title,
    this.onBackPressed,
    this.fallbackRouteName = RouteNames.home,
    this.fallbackPathParameters,
    this.iconColor,
    this.titleColor,
    this.titleTextStyle,
    this.leading,
    this.showBackButton = true,
    this.trailing,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      forceMaterialTransparency: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      leading: leading ??
          (showBackButton
              ? AppBackButton(
                  color: iconColor ?? Theme.of(context).colorScheme.onSurface,
                  onPressed: onBackPressed,
                  fallbackRouteName: fallbackRouteName,
                  fallbackPathParameters: fallbackPathParameters,
                )
              : null),
      title: Text(
        title,
        textAlign: TextAlign.center,
        style: titleTextStyle ??
            AppTypography.titleLarge.copyWith(
              fontWeight: FontWeight.w700,
              color: titleColor ?? Theme.of(context).colorScheme.onSurface,
              letterSpacing: -0.2,
            ),
      ),
      actions: trailing != null
          ? [trailing!]
          : actions,
    );
  }
}
