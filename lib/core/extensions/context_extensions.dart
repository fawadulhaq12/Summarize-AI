import 'package:flutter/material.dart';
import '../widgets/app_feedback.dart';

export '../widgets/app_feedback.dart'
    show FeedbackTone, AppFeedbackMessenger, feedbackMessage;

extension ContextExtensions on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get textTheme => Theme.of(this).textTheme;
  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  MediaQueryData get mediaQuery => MediaQuery.of(this);
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => screenSize.width;
  double get screenHeight => screenSize.height;

  bool get isMobile => screenWidth < 600;
  bool get isTablet => screenWidth >= 600 && screenWidth <= 1024;
  bool get isDesktop => screenWidth > 1024;

  void showSnackBar(
    String message, {
    bool isError = false,
    SnackBarAction? action,
    FeedbackTone? tone,
  }) {
    ScaffoldMessenger.maybeOf(this)?.showFeedback(
      message,
      tone: tone ?? (isError ? FeedbackTone.error : FeedbackTone.info),
      action: action,
    );
  }
}
