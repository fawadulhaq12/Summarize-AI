import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/learning_category_icon.dart';

Color quizBackground(BuildContext context) {
  final colors = AppColors.of(context);
  return colors.isDark ? colors.background : const Color(0xFFF1F6E7);
}

Color studySessionTextColor(BuildContext context) =>
    AppColors.of(context).isDark ? AppColors.darkTextPrimary : Colors.black;

ThemeData studySessionTextTheme(BuildContext context) {
  final theme = Theme.of(context);
  final color = studySessionTextColor(context);
  return theme.copyWith(
    textTheme: theme.textTheme.apply(bodyColor: color, displayColor: color),
  );
}

String quizOption(int index, String text) =>
    '${String.fromCharCode(65 + index)}. $text';

enum StudyQuizStatus {
  correct('Correct', Icons.check_rounded),
  incorrect('Incorrect', Icons.close_rounded),
  unanswered('Unanswered', Icons.circle),
  upcoming('Upcoming', Icons.schedule_rounded),
  missed('Missed', Icons.schedule_rounded),
  cancelled('Cancelled', Icons.remove_rounded);

  const StudyQuizStatus(this.label, this.icon);
  final String label;
  final IconData icon;

  Color foreground(BuildContext context) {
    final colors = AppColors.of(context);
    return switch (this) {
      correct => colors.foreground(AppColors.studyWizardPrimary),
      incorrect => colors.error,
      missed || unanswered => colors.foreground(const Color(0xFF87420B)),
      _ => colors.textSecondary,
    };
  }

  Color background(BuildContext context) {
    final colors = AppColors.of(context);
    return switch (this) {
      correct => colors.successLight,
      incorrect => colors.errorLight,
      missed || unanswered => colors.warningLight,
      _ => colors.secondaryLight,
    };
  }

  Color labelForeground(BuildContext context) {
    final colors = AppColors.of(context);
    if (colors.isDark) return foreground(context);
    return switch (this) {
      correct => const Color(0xFF20450E),
      incorrect => const Color(0xFF6A0B0E),
      unanswered || missed => const Color(0xFF35190A),
      _ => colors.textPrimary,
    };
  }
}

StudyQuizStatus quizStatus({
  required DateTime at,
  required DateTime now,
  required String? status,
  required List<int> answer,
  required List<int> correct,
}) {
  if (answer.isNotEmpty && correct.isNotEmpty) {
    return answer.length == correct.length &&
            answer.toSet().containsAll(correct)
        ? StudyQuizStatus.correct
        : StudyQuizStatus.incorrect;
  }
  if (status == 'cancelled') return StudyQuizStatus.cancelled;
  return at.isAfter(now)
      ? StudyQuizStatus.upcoming
      : StudyQuizStatus.unanswered;
}

List<int> quizIndices(Object? value) =>
    value is List ? value.whereType<int>().toList() : const [];

class StudyQuizBadge extends StatelessWidget {
  const StudyQuizBadge(
    this.status, {
    super.key,
    this.showIcon = true,
    this.label,
  });
  final StudyQuizStatus status;
  final bool showIcon;
  final String? label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: status.background(context),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showIcon) ...[
          Icon(status.icon, size: 13, color: status.foreground(context)),
          const SizedBox(width: 4),
        ],
        Text(
          label ?? status.label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: status.labelForeground(context),
          ),
        ),
      ],
    ),
  );
}

class StudyQuizHeading extends StatelessWidget {
  const StudyQuizHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.category = LearningCategory.quiz,
  });

  final String title;
  final Widget? subtitle;
  final LearningCategory category;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LearningCategoryIcon(category),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (subtitle != null) ...[const SizedBox(height: 8), subtitle!],
          ],
        ),
      ),
    ],
  );
}

class StudyQuizPanel extends StatelessWidget {
  const StudyQuizPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outline(const Color(0xFFCAD1C0))),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}
