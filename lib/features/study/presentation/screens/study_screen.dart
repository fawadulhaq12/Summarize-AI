import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../navigation/presentation/widgets/app_drawer.dart';

class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key});

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  int _selectedTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      drawer: context.isMobile ? const AppDrawer() : null,
      appBar: AppBar(
        title: const Text('Study Center'),
        actions: [
          IconButton(
            icon: const Icon(Icons.checklist_rounded),
            tooltip: 'Daily Study Goals',
            onPressed: () => context.pushNamed(RouteNames.dailyStudyGoals),
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month_rounded),
            tooltip: 'Revision Calendar',
            onPressed: () => context.pushNamed(RouteNames.revisionCalendar),
          ),
          IconButton(
            icon: const Icon(Icons.settings_suggest_rounded),
            tooltip: 'Study Plan Setup',
            onPressed: () => context.pushNamed(
              RouteNames.studyPlanSetup,
              pathParameters: {'id': 'doc-1'},
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Smart Review Card
            AppCard(
              onTap: () => context.pushNamed(RouteNames.recall),
              padding: const EdgeInsets.all(AppSpacing.md),
              backgroundColor: AppColors.primaryLight,
              child: Row(
                children: [
                  const Icon(Icons.psychology_outlined, color: AppColors.primary, size: 28),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Smart Review Dashboard', style: AppTypography.titleSmall.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700)),
                        Text('Review due concepts and items', style: AppTypography.bodySmall.copyWith(color: AppColors.primary)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: AppColors.primary),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            
            // Study Mode Selector
            Row(
              children: [
                _TabButton(
                  title: 'MCQ Practice',
                  icon: Icons.quiz_outlined,
                  isSelected: _selectedTabIndex == 0,
                  onTap: () => setState(() => _selectedTabIndex = 0),
                ),
                const SizedBox(width: AppSpacing.sm),
                _TabButton(
                  title: 'Flashcards',
                  icon: Icons.style_outlined,
                  isSelected: _selectedTabIndex == 1,
                  onTap: () => setState(() => _selectedTabIndex = 1),
                ),
                const SizedBox(width: AppSpacing.sm),
                _TabButton(
                  title: 'AI Chat',
                  icon: Icons.chat_bubble_outline_rounded,
                  isSelected: _selectedTabIndex == 2,
                  onTap: () => setState(() => _selectedTabIndex = 2),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // Active Study Card (e.g. Question / Flashcard preview)
            if (_selectedTabIndex == 0) _buildMcqPreview(context),
            if (_selectedTabIndex == 1) _buildFlashcardPreview(context),
            if (_selectedTabIndex == 2) _buildAiChatPreview(context),
          ],
        ),
      ),
    );
  }

  Widget _buildMcqPreview(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question 2 of 10',
                    style: AppTypography.titleSmall.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                  Row(
                    children: const [
                      Icon(
                        Icons.timer_outlined,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                      SizedBox(width: 4),
                      Text(
                        '02:45',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Which algorithm is commonly used for classification tasks?',
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _McqOption(label: 'Linear Regression', isSelected: false),
              const SizedBox(height: AppSpacing.sm),
              _McqOption(label: 'K-Means Clustering', isSelected: false),
              const SizedBox(height: AppSpacing.sm),
              _McqOption(
                label: 'Decision Trees',
                isSelected: true,
                isCorrect: true,
              ),
              const SizedBox(height: AppSpacing.sm),
              _McqOption(
                label: 'Principal Component Analysis',
                isSelected: false,
              ),
              const SizedBox(height: AppSpacing.lg),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.successLight,
                  borderRadius: AppSpacing.roundedMd,
                ),
                child: Row(
                  children: const [
                    Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.success,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Correct! Decision Trees are widely used for classification as they handle both categorical and numerical data.',
                        style: TextStyle(
                          color: Color(0xFF166534),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFlashcardPreview(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text(
                'Card 1 of 15',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              Icon(Icons.flip_to_back_rounded, color: AppColors.textTertiary),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            'What is Overfitting?',
            style: AppTypography.headlineMedium.copyWith(
              fontWeight: FontWeight.w800,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            'Overfitting occurs when a machine learning model learns the training data too well, capturing noise and outliers, resulting in poor generalization on unseen data.',
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          Text(
            'Tap to flip card',
            style: AppTypography.labelSmall.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiChatPreview(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFFE0F2FE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Color(0xFF0284C7),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'RecallAI Study Assistant',
                style: AppTypography.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: AppSpacing.roundedMd,
            ),
            child: const Text(
              'Explain the difference between supervised and unsupervised learning with examples.',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: AppSpacing.roundedMd,
            ),
            child: const Text(
              'Supervised learning trains on labeled data (e.g. Classification & Regression).\nUnsupervised learning discovers hidden patterns in unlabeled data (e.g. Clustering & PCA).',
              style: TextStyle(color: AppColors.textPrimary, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _TabButton({
    required this.title,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.roundedMd,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : AppColors.surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.textSecondary,
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: AppTypography.labelSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _McqOption extends StatelessWidget {
  final String label;
  final bool isSelected;
  final bool isCorrect;

  const _McqOption({
    required this.label,
    required this.isSelected,
    this.isCorrect = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isSelected
            ? (isCorrect ? AppColors.successLight : AppColors.primaryLight)
            : AppColors.surface,
        borderRadius: AppSpacing.roundedMd,
        border: Border.all(
          color: isSelected
              ? (isCorrect ? AppColors.success : AppColors.primary)
              : AppColors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            isSelected
                ? (isCorrect
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_checked)
                : Icons.radio_button_off,
            color: isSelected
                ? (isCorrect ? AppColors.success : AppColors.primary)
                : AppColors.textTertiary,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
