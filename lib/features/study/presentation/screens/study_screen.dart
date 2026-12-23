import '../../../../core/widgets/app_feedback.dart';
import '../../../../core/widgets/learning_category_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/api_learning_practice_repository.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../../../core/widgets/app_button.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';

class StudyScreen extends ConsumerStatefulWidget {
  const StudyScreen({super.key, this.documentId});
  final String? documentId;

  @override
  ConsumerState<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends ConsumerState<StudyScreen> {
  int _selectedTabIndex = 0;
  final _question = TextEditingController();
  Map<String, dynamic>? _answer;
  String? _answerError;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    if (widget.documentId != null) _selectedTabIndex = 2;
  }

  @override
  void dispose() {
    _question.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppTransparentAppBar(
        title: 'Study Center',
        fallbackRouteName: RouteNames.home,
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
            onPressed: () => context.pushNamed(RouteNames.studyPlanSetup),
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
              backgroundColor: AppColors.of(context).primaryLight,
              child: Row(
                children: [
                  Icon(
                    Icons.psychology_outlined,
                    color: AppColors.of(context).primaryAccent,
                    size: 28,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smart Review Dashboard',
                          style: AppTypography.of(context).titleSmall!.copyWith(
                            color: AppColors.of(context).primaryAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Review due concepts and items',
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).primaryAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: AppColors.of(context).primaryAccent,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            // Study Mode Selector
            Row(
              children: [
                _TabButton(
                  title: 'MCQ Practice',
                  icon: LearningCategory.quiz.icon,
                  isSelected: _selectedTabIndex == 0,
                  onTap: () => setState(() => _selectedTabIndex = 0),
                ),
                const SizedBox(width: AppSpacing.sm),
                _TabButton(
                  title: 'Flashcards',
                  icon: LearningCategory.flashcards.icon,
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

  Future<void> _chooseDocument(BuildContext context, String route) async {
    try {
      final documents = await ref.read(documentsNotifierProvider.future);
      if (!context.mounted) return;
      if (documents.isEmpty) {
        context.goNamed(RouteNames.documents);
        return;
      }
      final selected = await showDialog<String>(
        context: context,
        builder: (dialog) => SimpleDialog(
          title: const Text('Choose study material'),
          children: documents
              .map(
                (doc) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(dialog, doc.id),
                  child: Text(doc.title),
                ),
              )
              .toList(),
        ),
      );
      if (selected != null && context.mounted) {
        if (route == 'studyCenter') {
          context.pushNamed(route, queryParameters: {'documentId': selected});
        } else {
          context.pushNamed(route, pathParameters: {'id': selected});
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showFeedback(
          'Could not load your documents. Please try again.',
          tone: FeedbackTone.error,
        );
      }
    }
  }

  Widget _buildMcqPreview(BuildContext context) => _practiceCard(
    context,
    title: 'Practice MCQs',
    description: 'Choose an uploaded document to generate your questions.',
    button: 'Choose document',
    route: RouteNames.mcqGenerator,
  );

  Widget _buildFlashcardPreview(BuildContext context) => _practiceCard(
    context,
    title: 'Review flashcards',
    description: 'Choose an uploaded document to review its learning material.',
    button: 'Choose document',
    route: RouteNames.flashcards,
  );

  Widget _practiceCard(
    BuildContext context, {
    required String title,
    required String description,
    required String button,
    required String route,
  }) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppTypography.of(context).titleMedium),
        const SizedBox(height: AppSpacing.md),
        Text(description, style: AppTypography.of(context).bodyMedium),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: button,
          onPressed: () => _chooseDocument(context, route),
        ),
      ],
    ),
  );

  Future<void> _ask() async {
    if (_asking ||
        _question.text.trim().length < 3 ||
        widget.documentId == null) {
      return;
    }
    setState(() {
      _asking = true;
      _answerError = null;
      _answer = null;
    });
    try {
      final response = await ref
          .read(dioClientProvider)
          .dio
          .post(
            '/documents/${widget.documentId}/ask',
            data: {'question': _question.text.trim()},
            options: Options(receiveTimeout: const Duration(seconds: 55)),
          );
      if (mounted) {
        setState(
          () => _answer = Map<String, dynamic>.from(response.data as Map),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _answerError = learningPracticeError(error));
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  Widget _buildAiChatPreview(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'AI Study Assistant',
          style: AppTypography.of(context).titleMedium,
        ),
        const SizedBox(height: AppSpacing.md),
        if (widget.documentId == null) ...[
          Text(
            'Choose a document to ask questions about its actual source material.',
            style: AppTypography.of(context).bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Choose document',
            onPressed: () => _chooseDocument(context, 'studyCenter'),
          ),
        ] else ...[
          Text(
            ref
                    .watch(documentDetailsProvider(widget.documentId!))
                    .valueOrNull
                    ?.title ??
                'Selected document',
            style: AppTypography.of(context).bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _question,
            maxLength: 600,
            minLines: 2,
            maxLines: 4,
            enabled: !_asking,
            decoration: const InputDecoration(
              hintText: 'Ask a question about this document',
            ),
            onChanged: (_) => setState(() {}),
          ),
          AppButton(
            label: 'Ask',
            isLoading: _asking,
            onPressed: _asking || _question.text.trim().length < 3
                ? null
                : _ask,
          ),
          if (_answerError != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _answerError!,
              style: TextStyle(color: AppColors.of(context).error),
            ),
          ],
          if (_answer != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              _answer!['answer'] as String,
              style: AppTypography.of(context).bodyMedium,
            ),
            for (final item in _answer!['evidence'] as List) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                item['reference'] as String,
                style: AppTypography.of(context).labelMedium,
              ),
              Text(
                item['quote'] as String,
                style: AppTypography.of(context).bodySmall,
              ),
            ],
          ],
        ],
      ],
    ),
  );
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
            color: isSelected
                ? AppColors.primary
                : AppColors.of(context).surface,
            borderRadius: AppSpacing.roundedMd,
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : AppColors.of(context).border,
            ),
          ),
          child: Column(
            children: [
              if (LearningCategory.forIcon(icon) case final category?)
                LearningCategoryIcon(category, size: 26)
              else
                Icon(
                  icon,
                  size: 18,
                  color: isSelected
                      ? Colors.white
                      : AppColors.of(context).textSecondary,
                ),
              const SizedBox(height: 4),
              Text(
                title,
                style: AppTypography.of(context).labelSmall!.copyWith(
                  fontWeight: FontWeight.w600,
                  color: isSelected
                      ? Colors.white
                      : AppColors.of(context).textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
