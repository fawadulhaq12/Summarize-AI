import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/entities/dashboard_entities.dart';

class QuickActions extends StatelessWidget {
  final List<QuickActionItem>? items;

  const QuickActions({super.key, this.items});

  static const List<QuickActionItem> defaultActions = [
    QuickActionItem(
      id: 'qa_summary',
      title: 'Summarize\nDocument',
      icon: LearningCategoryIcons.summary,
      color: Color(0xFF4355F5),
      backgroundColor: Color(0xFFEEF2FF),
      route: '',
    ),
    QuickActionItem(
      id: 'qa_mcqs',
      title: 'Generate\nMCQs',
      icon: LearningCategoryIcons.quiz,
      color: Color(0xFF8B5CF6),
      backgroundColor: Color(0xFFF5F3FF),
      route: '',
    ),
    QuickActionItem(
      id: 'qa_flashcards',
      title: 'Create\nFlashcards',
      icon: LearningCategoryIcons.flashcards,
      color: Color(0xFFF59E0B),
      backgroundColor: Color(0xFFFEF3C7),
      route: '',
    ),
    QuickActionItem(
      id: 'qa_study_plan',
      title: 'Create\nStudy Plan',
      icon: Icons.calendar_month_rounded,
      color: Color(0xFF10B981),
      backgroundColor: Color(0xFFD1FAE5),
      route: '',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final actionsToDisplay = (items != null && items!.isNotEmpty)
        ? items!
        : defaultActions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: AppTypography.of(context).titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
            color: AppColors.of(context).textPrimary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: actionsToDisplay.map((item) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: _QuickActionCard(item: item),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final QuickActionItem item;

  const _QuickActionCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          if (item.id == 'qa_summary') {
            context.pushNamed(RouteNames.uploadDocument);
          } else if (item.id == 'qa_mcqs') {
            context.pushNamed(
              RouteNames.mcqGenerator,
              pathParameters: {'id': 'doc-1'},
            );
          } else if (item.id == 'qa_flashcards') {
            context.pushNamed(
              RouteNames.flashcards,
              pathParameters: {'id': 'doc-1'},
            );
          } else if (item.id == 'qa_study_plan') {
            context.pushNamed(
              RouteNames.studyPlanSetup,
              pathParameters: {'id': 'doc-1'},
            );
          }
        },
        borderRadius: AppSpacing.roundedMd,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(color: AppColors.of(context).border),
            boxShadow: AppSpacing.subtleShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.backgroundColor,
                  shape: BoxShape.circle,
                ),
                child: switch (LearningCategory.forIcon(item.icon)) {
                  final category? => LearningCategoryIcon(category, size: 44),
                  null => Icon(item.icon, color: item.color, size: 22),
                },
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.title,
                  textAlign: TextAlign.center,
                  style: AppTypography.of(context).labelSmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.of(context).textPrimary,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
