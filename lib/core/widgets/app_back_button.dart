import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../app/router/route_names.dart';

class AppBackButton extends StatelessWidget {
  final Color? color;
  final VoidCallback? onPressed;
  final String fallbackRouteName;
  final Map<String, String>? fallbackPathParameters;

  const AppBackButton({
    super.key,
    this.color,
    this.onPressed,
    this.fallbackRouteName = RouteNames.home,
    this.fallbackPathParameters,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(Icons.arrow_back_rounded, color: color),
      tooltip: 'Back',
      onPressed: onPressed ??
          () {
            try {
              if (context.canPop()) {
                context.pop();
                return;
              }
            } catch (_) {}
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              try {
                context.goNamed(
                  fallbackRouteName,
                  pathParameters: fallbackPathParameters ?? const {},
                );
              } catch (_) {}
            }
          },
    );
  }
}
