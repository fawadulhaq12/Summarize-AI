import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

enum FeedbackTone {
  success(
    'Success',
    Icons.check_circle_outline,
    Color(0xFF236037),
    Color(0xFFB3DFBC),
  ),
  warning(
    'Attention needed',
    Icons.warning_amber_rounded,
    Color(0xFF754707),
    Color(0xFFFFD78D),
  ),
  error(
    'Something went wrong',
    Icons.error_outline,
    Color(0xFF952D2D),
    Color(0xFFFFB4AC),
  ),
  info('Information', Icons.info_outline, Color(0xFF235486), Color(0xFFB8D8FF));

  const FeedbackTone(this.heading, this.icon, this.light, this.dark);
  final String heading;
  final IconData icon;
  final Color light;
  final Color dark;

  Color foreground(BuildContext context) =>
      AppColors.of(context).isDark ? dark : light;
  Color background(BuildContext context) => Color.alphaBlend(
    foreground(context).withValues(alpha: .09),
    AppColors.of(context).surface,
  );
}

class AppFeedbackBanner extends StatelessWidget {
  const AppFeedbackBanner({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    const tone = FeedbackTone.warning;
    final foreground = tone.foreground(context);
    return Semantics(
      liveRegion: true,
      child: Material(
        color: tone.background(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: foreground.withValues(alpha: .2)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
          child: Row(
            children: [
              Icon(Icons.wifi_off_outlined, color: foreground, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    feedbackMessage(message),
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: foreground),
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}

String feedbackMessage(String message) {
  final text = message.trim().replaceFirst(
    RegExp(r'^(?:Exception|StateError):\s*'),
    '',
  );
  if (text.isEmpty ||
      RegExp(
        r'\b(?:PostgrestException|DioException|SocketException|AuthApiException|PlatformException|stack trace|Traceback|SQLSTATE|PGRST\d+|42501|23505|https?://|\w+Exception\()|\n\s*#\d+|\{"(?:code|message|detail)"',
        caseSensitive: false,
      ).hasMatch(text)) {
    return 'Please try again. If the problem continues, check your connection.';
  }
  return text;
}

class _FeedbackEntry {
  const _FeedbackEntry(this.key, this.controller);
  final String key;
  final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> controller;
}

final _feedback = Expando<_FeedbackEntry>();

extension AppFeedbackMessenger on ScaffoldMessengerState {
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showFeedback(
    String message, {
    FeedbackTone tone = FeedbackTone.info,
    String? title,
    String? incident,
    SnackBarAction? action,
    Duration? duration,
    bool persistent = false,
    bool queue = false,
  }) {
    if (!mounted) return null;
    final detail = feedbackMessage(message);
    final key = incident ?? '${tone.name}:$detail';
    final previous = _feedback[this];
    if (!queue && previous?.key == key) return previous?.controller;
    if (!queue) {
      clearSnackBars();
    }
    final colors = AppColors.of(context);
    final foreground = tone.foreground(context);
    final controller = showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: foreground.withValues(alpha: .2)),
        ),
        elevation: 2,
        backgroundColor: tone.background(context),
        showCloseIcon: persistent,
        closeIconColor: foreground,
        duration: persistent
            ? const Duration(days: 365)
            : duration ?? const Duration(seconds: 4),
        actionOverflowThreshold: .27,
        action: action == null
            ? null
            : SnackBarAction(
                label: action.label,
                onPressed: () {
                  if (_feedback[this]?.key == key) _feedback[this] = null;
                  action.onPressed();
                },
                textColor: colors.primaryDarkAccent,
              ),
        content: Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(tone.icon, color: foreground, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title ?? tone.heading,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    _feedback[this] = _FeedbackEntry(key, controller);
    controller.closed.then((_) {
      if (identical(_feedback[this]?.controller, controller)) {
        _feedback[this] = null;
      }
    });
    return controller;
  }

  void resolveFeedback(String incident) {
    if (mounted && _feedback[this]?.key == incident) hideCurrentSnackBar();
  }
}
