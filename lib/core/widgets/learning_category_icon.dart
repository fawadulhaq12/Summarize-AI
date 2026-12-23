import 'package:flutter/material.dart';

abstract final class LearningCategoryIcons {
  static const summary = Icons.description_rounded;
  static const quiz = Icons.quiz_rounded;
  static const flashcards = Icons.layers_rounded;
  static const keyPoints = Icons.format_list_bulleted_rounded;
  static const tasks = Icons.event_available_rounded;
  static const system = Icons.info_rounded;
}

enum LearningCategory {
  summary(
    'Summary',
    LearningCategoryIcons.summary,
    Color(0xFF2459A6),
    Color(0xFFB4CFFF),
  ),
  quiz(
    'Quiz',
    LearningCategoryIcons.quiz,
    Color(0xFF6941A5),
    Color(0xFFD7BEFF),
  ),
  flashcards(
    'Flashcards',
    LearningCategoryIcons.flashcards,
    Color(0xFF995016),
    Color(0xFFFFCB92),
  ),
  keyPoints(
    'Key Points',
    LearningCategoryIcons.keyPoints,
    Color(0xFF39713B),
    Color(0xFFB7DEAE),
  ),
  tasks(
    'Daily Tasks',
    LearningCategoryIcons.tasks,
    Color(0xFF146F6A),
    Color(0xFFA5E3DA),
  ),
  system(
    'System',
    LearningCategoryIcons.system,
    Color(0xFF486487),
    Color(0xFFC4D7FA),
  );

  const LearningCategory(this.label, this.icon, this.light, this.dark);
  final String label;
  final IconData icon;
  final Color light;
  final Color dark;

  static LearningCategory? forIcon(IconData icon) {
    for (final category in values) {
      if (category.icon == icon) return category;
    }
    return null;
  }

  Color foreground(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

class LearningCategoryIcon extends StatelessWidget {
  const LearningCategoryIcon(this.category, {super.key, this.size = 36});

  final LearningCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = category.foreground(context);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: category.label,
      image: true,
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color.alphaBlend(
              color.withValues(alpha: 0.12),
              scheme.surface,
            ),
          ),
          child: Icon(category.icon, size: size * 0.56, color: color),
        ),
      ),
    );
  }
}
