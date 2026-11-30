import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/services/document_picker_service.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/services/study_workload_estimator.dart';
import '../providers/study_plan_provider.dart';
import '../widgets/app_calendar.dart';

IconData _getFileIcon(String? fileName) {
  if (fileName == null) return Icons.insert_drive_file_rounded;
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
  if (lower.endsWith('.ppt') || lower.endsWith('.pptx')) return Icons.present_to_all_rounded;
  if (lower.endsWith('.docx') || lower.endsWith('.doc')) return Icons.description_rounded;
  if (lower.endsWith('.txt')) return Icons.text_snippet_rounded;
  return Icons.insert_drive_file_rounded;
}

class StudyPlanSetupScreen extends ConsumerStatefulWidget {
  final String? documentId;
  final int initialStep;
  final String? documentTitle;
  final String? overview;
  final List<String>? keyPoints;
  final String? sourceType;

  const StudyPlanSetupScreen({
    super.key,
    this.documentId,
    this.initialStep = 0,
    this.documentTitle,
    this.overview,
    this.keyPoints,
    this.sourceType,
  });

  @override
  ConsumerState<StudyPlanSetupScreen> createState() =>
      _StudyPlanSetupScreenState();
}

class _StudyPlanSetupScreenState extends ConsumerState<StudyPlanSetupScreen> {
  late int _currentStep;
  bool _isProcessing = false;
  bool _shortPeriodWarningDismissed = false;
  bool _isCustomMode = false;

  @override
  void initState() {
    super.initState();
    _currentStep = widget.initialStep;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.documentTitle != null || widget.keyPoints != null) {
        final notifier = ref.read(
          studyPlanSetupNotifierProvider(widget.documentId).notifier,
        );
        final wordCount =
            widget.overview?.trim().split(RegExp(r'\s+')).length ?? 350;
        final pageCount = (wordCount / 300).ceil().clamp(1, 9999);
        final effectiveTopics =
            (widget.keyPoints != null && widget.keyPoints!.isNotEmpty)
                ? widget.keyPoints!
                : [widget.documentTitle ?? 'Core Study Material'];

        notifier.setDocument(
          id:
              widget.documentId ??
              'doc-${DateTime.now().millisecondsSinceEpoch}',
          title: widget.documentTitle ?? 'Study Material',
          fileName: widget.documentTitle ?? 'Study Material',
          topics: effectiveTopics,
          wordCount: wordCount,
          pageCount: pageCount,
        );
      }
    });
  }

  void _nextStep() {
    if (_currentStep == 1) {
      final plan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
      if (plan.startDate == null) {
        final rec = StudyWorkloadEstimator.standard.estimate(
          wordCount: plan.wordCount,
          pageCount: plan.pageCount,
          topicCount: plan.selectedTopics.isNotEmpty
              ? plan.selectedTopics.length
              : plan.availableTopics.length,
          learningModes: plan.learningModes,
          fileSize: plan.fileSize,
        );
        ref
            .read(studyPlanSetupNotifierProvider(widget.documentId).notifier)
            .setDateRange(rec.startDate, rec.endDate);
      }
    }
    setState(() {
      _currentStep++;
    });
  }

  void _prevStep() {
    setState(() {
      _currentStep--;
    });
  }

  Future<void> _pickFile(StudyPlanSetupNotifier notifier) async {
    final pickerResult = await DocumentPickerService.pickDocument(
      allowedExtensions: DocumentPickerService.studyPlannerExtensions,
      withData: true,
    );

    if (pickerResult.isCancelled) {
      return;
    }

    if (pickerResult.userErrorMessage != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              pickerResult.userErrorMessage!,
              style: AppTypography.bodyMedium.copyWith(color: Colors.white),
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }

    if (pickerResult.file != null) {
      final file = pickerResult.file!;
      final wordCount = file.extractedText?.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      final pageCount = wordCount != null ? (wordCount / 300).ceil().clamp(1, 9999) : null;
      notifier.setDocument(
        id: 'doc-${DateTime.now().millisecondsSinceEpoch}',
        title: file.name,
        fileName: file.name,
        fileSize: file.sizeBytes,
        topics: file.extractedTopics,
        wordCount: wordCount,
        pageCount: pageCount,
      );
    }
  }

  Future<void> _handleSavePlan() async {
    final hasPermission = await _requestNotificationPermission(context);
    if (!hasPermission) return; // User denied or dismissed

    final notifier = ref.read(
      studyPlanSetupNotifierProvider(widget.documentId).notifier,
    );
    setState(() => _isProcessing = true);

    // Simulate API delay
    await Future.delayed(const Duration(seconds: 1));

    final success = await notifier.savePlan();
    setState(() => _isProcessing = false);

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Study plan created.',
            style: AppTypography.bodyMedium.copyWith(color: Colors.white),
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    }
  }

  Future<bool> _requestNotificationPermission(BuildContext context) async {
    // Check if permissions are already granted in a real app.
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text(
              'Enable Notifications',
              style: AppTypography.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            content: Text(
              'Summarize AI needs notification permission to deliver your scheduled revision prompts.',
              style: AppTypography.bodyMedium,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text(
                  'Not Now',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Allow'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(studyPlanSetupNotifierProvider(widget.documentId));
    final notifier = ref.read(
      studyPlanSetupNotifierProvider(widget.documentId).notifier,
    );

    // Step sequence
    final steps = [
      _buildStep1AddMaterial(plan, notifier),
      _buildStep2RevisionFormat(plan, notifier),
      _buildStep3StudyPeriod(plan, notifier),
      _buildStep4TimeWindow(plan, notifier),
      _buildStep5Frequency(plan, notifier),
      _buildStep6Configuration(plan, notifier),
      _buildStep7Review(plan),
    ];

    final isLastStep = _currentStep == steps.length - 1;

    // Validation for next step
    bool canProceed = true;
    if (_currentStep == 0 && (plan.documentId == null || plan.documentId!.isEmpty)) canProceed = false;
    if (_currentStep == 1 && plan.learningModes.isEmpty) canProceed = false;
    if (_currentStep == 2 && (plan.effectiveStartDate == null || plan.effectiveEndDate == null || plan.effectiveEndDate!.isBefore(plan.effectiveStartDate!))) canProceed = false;
    if (_currentStep == 3 && plan.activeWindowMinutes <= 0) canProceed = false;
    if (_currentStep == 4 && !plan.isScheduleValid) canProceed = false;
    if (_currentStep == 5) {
      // Step 6 validation
      if (plan.selectedTopics.isEmpty) {
        canProceed = false;
      }
    }

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTransparentAppBar(
        title: 'Create Study Plan',
        fallbackRouteName: RouteNames.study,
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: _currentStep == 0
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: FractionallySizedBox(
                        widthFactor: 0.85,
                        child: AppButton(
                          label: 'Continue',
                          isLoading: _isProcessing,
                          onPressed: canProceed ? _nextStep : null,
                          backgroundColor: AppColors.primaryDark,
                          textColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: AppButton.outline(
                        label: 'Back',
                        onPressed: _isProcessing ? null : _prevStep,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: isLastStep ? 'Create Study Plan' : 'Continue',
                        isLoading: _isProcessing,
                        onPressed: canProceed
                            ? (isLastStep ? _handleSavePlan : _nextStep)
                            : null,
                        backgroundColor: AppColors.primaryDark,
                        textColor: Colors.white,
                      ),
                    ),
                  ],
                ),
        ),
      ),
      body: Column(
        children: [
          // Progress Indicator
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(steps.length, (index) {
                final isActive = index <= _currentStep;
                return Expanded(
                  child: Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: isActive ? AppColors.primary : AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: steps[_currentStep],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1AddMaterial(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 1 of 7',
          style: AppTypography.labelMedium.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Add Study Material',
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),
        if (plan.documentId != null && plan.documentId!.isNotEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  _getFileIcon(plan.fileName),
                  color: AppColors.primary,
                  size: 40,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        plan.fileName ?? plan.documentTitle ?? 'Document',
                        style: AppTypography.titleMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        plan.fileSize != null
                            ? '${(plan.fileSize! / 1024 / 1024).toStringAsFixed(1)} MB'
                            : 'Ready to use',
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => _pickFile(notifier),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        minimumSize: const Size(80, 36),
                      ),
                      child: const Text('Replace'),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () {
                        notifier.clearDocument();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Document removed'),
                            behavior: SnackBarBehavior.floating,
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.error,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        minimumSize: const Size(80, 36),
                      ),
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              ],
            ),
          )
        else
          InkWell(
            onTap: () => _pickFile(notifier),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.border,
                  style: BorderStyle.solid,
                ),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.upload_file_rounded,
                    size: 48,
                    color: AppColors.primary,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Upload Study Material',
                    style: AppTypography.titleMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'PDF, PPTX, DOCX, TXT',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Browse Files',
                      style: AppTypography.labelMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStep2RevisionFormat(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 2 of 7',
          style: AppTypography.labelMedium.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'What would you like to receive?',
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 0.95,
          children: LearningMode.values.map((mode) {
            final isSelected = plan.learningModes.contains(mode);
            return InkWell(
              onTap: () => notifier.toggleLearningMode(mode),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryLight
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? AppColors.primary : AppColors.border,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      mode.icon,
                      color: isSelected
                          ? AppColors.primaryDark
                          : AppColors.textSecondary,
                      size: 32,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      mode.label,
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSelected
                            ? AppColors.primaryDark
                            : AppColors.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _getModeDescription(mode),
                      style: AppTypography.bodySmall.copyWith(
                        color: isSelected
                            ? AppColors.primaryDark.withValues(alpha: 0.8)
                            : AppColors.textSecondary,
                        fontSize: 11,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildStep3StudyPeriod(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    final recommendation = StudyWorkloadEstimator.standard.estimate(
      wordCount: plan.wordCount,
      pageCount: plan.pageCount,
      topicCount: plan.selectedTopics.isNotEmpty
          ? plan.selectedTopics.length
          : plan.availableTopics.length,
      learningModes: plan.learningModes,
      fileSize: plan.fileSize,
    );

    // Initialize date range with recommendation if not yet set
    if (plan.startDate == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && plan.startDate == null) {
          notifier.setDateRange(recommendation.startDate, recommendation.endDate);
        }
      });
    }

    final isCustom = _isCustomMode ||
        (plan.totalDays != 1 &&
            plan.totalDays != 7 &&
            plan.totalDays != 14 &&
            plan.totalDays != 30);

    final isUsingRecommended = !_isCustomMode &&
        plan.effectiveStartDate != null &&
        plan.effectiveEndDate != null &&
        plan.totalDays == recommendation.recommendedDays;

    final baseStart = plan.effectiveStartDate ?? DateTime.now();

    // Preset configurations
    final presets = [
      {
        'label': recommendation.recommendedDays == 1 ? '1 Day · Recommended' : '1 Day',
        'days': 1,
        'isSelected': !isCustom && plan.totalDays == 1,
        'onTap': () {
          setState(() => _isCustomMode = false);
          notifier.setDateRange(baseStart, baseStart);
        },
      },
      {
        'label': recommendation.recommendedDays == 7 ? '1 Week · Recommended' : '1 Week',
        'days': 7,
        'isSelected': !isCustom && plan.totalDays == 7,
        'onTap': () {
          setState(() => _isCustomMode = false);
          notifier.setDateRange(baseStart, baseStart.add(const Duration(days: 6)));
        },
      },
      {
        'label': recommendation.recommendedDays == 14 ? '2 Weeks · Recommended' : '2 Weeks',
        'days': 14,
        'isSelected': !isCustom && plan.totalDays == 14,
        'onTap': () {
          setState(() => _isCustomMode = false);
          notifier.setDateRange(baseStart, baseStart.add(const Duration(days: 13)));
        },
      },
      {
        'label': recommendation.recommendedDays == 30 ? '1 Month · Recommended' : '1 Month',
        'days': 30,
        'isSelected': !isCustom && plan.totalDays == 30,
        'onTap': () {
          setState(() => _isCustomMode = false);
          notifier.setDateRange(baseStart, baseStart.add(const Duration(days: 29)));
        },
      },
      {
        'label': 'Custom',
        'days': -1,
        'isSelected': isCustom,
        'onTap': () {
          setState(() => _isCustomMode = true);
        },
      },
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 3 of 7',
          style: AppTypography.labelMedium.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Choose your study period',
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Select how long you want to spread your revision.',
          style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),

        // Document Workload Context Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Icon(_getFileIcon(plan.fileName), size: 20, color: AppColors.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${plan.fileName ?? plan.documentTitle ?? "Document"} • ${_formatNumber(recommendation.wordCount)} words • ${recommendation.pageCount} pages',
                  style: AppTypography.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Compact Recommendation Card
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.primaryDark,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recommended Study Period',
                      style: AppTypography.labelMedium.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${recommendation.recommendedDays} days',
                      style: AppTypography.titleMedium.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '“${recommendation.reason}”',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              ElevatedButton(
                onPressed: () {
                  setState(() => _isCustomMode = false);
                  notifier.setDateRange(
                    recommendation.startDate,
                    recommendation.endDate,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: isUsingRecommended
                      ? AppColors.primaryLight
                      : AppColors.primaryDark,
                  foregroundColor: isUsingRecommended
                      ? AppColors.primaryDark
                      : Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: isUsingRecommended
                        ? BorderSide(color: AppColors.primary.withValues(alpha: 0.5))
                        : BorderSide.none,
                  ),
                ),
                child: Text(
                  isUsingRecommended ? 'Applied' : 'Use Recommended',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Quick Duration Presets Row
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: presets.map((preset) {
            final isSelected = preset['isSelected'] as bool;
            final label = preset['label'] as String;
            final onTap = preset['onTap'] as VoidCallback;

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primaryDark : AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? AppColors.primaryDark : AppColors.border,
                      width: 1.2,
                    ),
                  ),
                  child: Text(
                    label,
                    style: AppTypography.labelMedium.copyWith(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Date-Range Calendar
        AppCalendar(
          startDate: plan.startDate,
          endDate: plan.endDate,
          firstDate: DateTime.now().subtract(const Duration(days: 1)),
          lastDate: DateTime.now().add(const Duration(days: 365)),
          onRangeChanged: (start, end) {
            setState(() => _isCustomMode = true);
            notifier.setDateRange(start, end);
          },
        ),

        // Study Period Range Summary Card
        if (plan.effectiveStartDate != null) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primaryLight.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_rounded,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Study period',
                        style: AppTypography.labelMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        plan.endDate == null
                            ? '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} ${plan.effectiveStartDate!.year} → Select an end date'
                            : (plan.totalDays == 1
                                ? '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} ${plan.effectiveStartDate!.year}'
                                : '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} ${plan.effectiveStartDate!.year} → ${plan.effectiveEndDate!.day} ${_getMonth(plan.effectiveEndDate!.month)} ${plan.effectiveEndDate!.year}'),
                        style: AppTypography.titleSmall.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: plan.endDate == null ? AppColors.textSecondary : AppColors.primaryDark,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    plan.endDate == null
                        ? 'Selecting...'
                        : (plan.totalDays == 1 ? '1 day' : '${plan.totalDays} days'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Subtle Large Document Warning (if selected duration is much shorter than recommended)
        if (recommendation.isShortPeriod(plan.totalDays) &&
            !_shortPeriodWarningDismissed) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        recommendation.shortPeriodWarning(plan.totalDays),
                        style: AppTypography.bodySmall.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () {
                        setState(() => _shortPeriodWarningDismissed = true);
                      },
                      child: Text(
                        'Keep ${plan.totalDays} days',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        notifier.setDateRange(
                          recommendation.startDate,
                          recommendation.endDate,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryDark,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 32),
                      ),
                      child: Text(
                        'Use Recommended ${recommendation.recommendedDays} days',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStep4TimeWindow(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 4 of 7',
          style: AppTypography.labelMedium.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'When should we send notifications?',
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: _buildTimePickerBox(
                context: context,
                label: 'FROM',
                hour: plan.activeStartHour,
                minute: plan.activeStartMinute,
                onChanged: (time) {
                  notifier.setActiveHours(
                    startHour: time.hour,
                    startMinute: time.minute,
                    endHour: plan.activeEndHour,
                    endMinute: plan.activeEndMinute,
                  );
                },
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            const Icon(
              Icons.arrow_forward_rounded,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _buildTimePickerBox(
                context: context,
                label: 'TO',
                hour: plan.activeEndHour,
                minute: plan.activeEndMinute,
                onChanged: (time) {
                  notifier.setActiveHours(
                    startHour: plan.activeStartHour,
                    startMinute: plan.activeStartMinute,
                    endHour: time.hour,
                    endMinute: time.minute,
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        if (plan.activeWindowMinutes > 0)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.access_time_filled_rounded,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Study window: ${(plan.activeWindowMinutes / 60).toStringAsFixed(1)} hours',
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'End time must be after start time.',
                  style: AppTypography.titleSmall.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildTimePickerBox({
    required BuildContext context,
    required String label,
    required int hour,
    required int minute,
    required ValueChanged<TimeOfDay> onChanged,
  }) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final m = minute.toString().padLeft(2, '0');
    final timeStr = '$h:$m $period';

    return InkWell(
      onTap: () async {
        final time = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: hour, minute: minute),
        );
        if (time != null) onChanged(time);
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTypography.labelMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              timeStr,
              style: AppTypography.titleLarge.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep5Frequency(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 5 of 7',
          style: AppTypography.labelMedium.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'How often should we notify you?',
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xl),

        Text(
          'Notify me every',
          style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [10, 15, 30, 60].map((mins) {
            final isSelected = plan.intervalMinutes == mins;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => notifier.setIntervalMinutes(mins),
                borderRadius: BorderRadius.circular(12),
                child: Ink(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : AppColors.border,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    mins == 60 ? '1 hour' : '$mins min',
                    style: AppTypography.titleSmall.copyWith(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),

        const SizedBox(height: AppSpacing.xl),

        Text(
          'Maximum notifications per day',
          style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: plan.maxNotifications > 1
                      ? () => notifier.setMaxNotifications(plan.maxNotifications - 1)
                      : null,
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(10)),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      Icons.remove_rounded,
                      color: plan.maxNotifications > 1 ? AppColors.primary : AppColors.textSecondary.withValues(alpha: 0.3),
                      size: 24,
                    ),
                  ),
                ),
              ),
              Container(
                width: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    vertical: BorderSide(color: AppColors.border, width: 1.5),
                  ),
                ),
                child: Text(
                  '${plan.maxNotifications}',
                  style: AppTypography.titleMedium.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => notifier.setMaxNotifications(plan.maxNotifications + 1),
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(10)),
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(Icons.add_rounded, color: AppColors.primary, size: 24),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${plan.maxNotifications} notifications/day × ${plan.totalDays} ${plan.totalDays == 1 ? "day" : "days"} = ${plan.totalPlanNotifications} total notifications across this plan',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: AppSpacing.xl),

        if (plan.validationErrorMessage != null)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.warning.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        plan.validationErrorMessage!,
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton.outline(
                  label: 'Use ${plan.maxPossibleNotifications}',
                  height: 40,
                  onPressed: () => notifier.setMaxNotifications(
                    plan.maxPossibleNotifications,
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppColors.success,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    '${plan.maxNotifications} notifications fit perfectly in this time window.',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStep6Configuration(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 6 of 7',
          style: AppTypography.labelMedium.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Configure Generated Content',
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),

        if (plan.learningModes.contains(LearningMode.quiz))
          _buildConfigSection(
            title: 'Quiz Settings',
            children: [
              _buildDropdown(
                label: 'Number of Questions',
                options: ['5 Questions', '10 Questions', '20 Questions', '50 Questions'],
                value: '${plan.quizQuestionCount} Questions',
                onChanged: (val) {
                  if (val != null) {
                    notifier.setQuizQuestionCount(int.parse(val.split(' ').first));
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildDropdown(
                label: 'Difficulty Level',
                options: ['Easy', 'Medium', 'Hard', 'Mixed'],
                value: plan.quizDifficulty,
                onChanged: (val) {
                  if (val != null) notifier.setQuizDifficulty(val);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildDropdown(
                label: 'Question Type',
                options: ['Single-Answer Multiple Choice', 'Multiple-Answer Multiple Choice', 'True / False'],
                value: plan.quizQuestionType,
                onChanged: (val) {
                  if (val != null) notifier.setQuizQuestionType(val);
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              _buildTopicsSelector(plan, notifier),
            ],
          ),

        if (plan.learningModes.contains(LearningMode.flashcards))
          _buildConfigSection(
            title: 'Flashcard Settings',
            children: [
              _buildFlashcardCountSelector(plan, notifier),
              const SizedBox(height: AppSpacing.xl),
              _buildTopicsSelector(plan, notifier),
            ],
          ),

        if (plan.learningModes.contains(LearningMode.summary))
          _buildConfigSection(
            title: 'Summary Settings',
            children: [
              _buildDropdown(
                label: 'Summary Length',
                options: ['Short', 'Medium', 'Detailed'],
                value: plan.summaryLength,
                onChanged: (val) {
                  if (val != null) notifier.setSummaryLength(val);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildTopicsSelector(plan, notifier),
            ],
          ),

        if (plan.learningModes.contains(LearningMode.keyPoints))
          _buildConfigSection(
            title: 'Key Point Settings',
            children: [
              _buildDropdown(
                label: 'Number of Key Points',
                options: ['5 points', '10 points', '15 points', '20 points'],
                value: '${plan.keyPointCount} points',
                onChanged: (val) {
                  if (val != null) {
                    notifier.setKeyPointCount(int.parse(val.split(' ').first));
                  }
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildTopicsSelector(plan, notifier),
            ],
          ),
      ],
    );
  }

  Widget _buildConfigSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ExpansionTile(
        title: Text(
          title,
          style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w700),
        ),
        initiallyExpanded: true,
        childrenPadding: const EdgeInsets.all(AppSpacing.lg).copyWith(top: 0),
        shape: const Border(),
        children: children,
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required List<String> options,
    String? value,
    ValueChanged<String?>? onChanged,
  }) {
    final selectedValue = (value != null && options.contains(value)) ? value : options.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: selectedValue,
              icon: const Icon(Icons.expand_more_rounded, color: AppColors.textSecondary, size: 20),
              dropdownColor: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              items: options
                  .map((e) => DropdownMenuItem(
                        value: e,
                        child: Text(
                          e,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ))
                  .toList(),
              onChanged: onChanged ?? (_) {},
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFlashcardCountSelector(StudyPlanModel plan, StudyPlanSetupNotifier notifier) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Flashcards to Generate',
          style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Creates a reusable notification pool.',
          style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [10, 20, 30, 50].map((count) {
            final isSelected = plan.flashcardCount == count;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => notifier.setFlashcardCount(count),
                borderRadius: BorderRadius.circular(12),
                child: Ink(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primary : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : AppColors.border,
                      width: 1.5,
                    ),
                  ),
                  child: Text(
                    '$count cards',
                    style: AppTypography.titleSmall.copyWith(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTopicsSelector(StudyPlanModel plan, StudyPlanSetupNotifier notifier) {
    final topics = plan.availableTopics.isNotEmpty
        ? plan.availableTopics
        : const [
            'Foundational Overview',
            'Core Mechanisms',
            'Key Applications',
            'Exam High-Yield Points',
          ];
    
    final selectedCount = plan.selectedTopics.length;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Concept Focus',
                  style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '$selectedCount of ${topics.length} selected',
                  style: AppTypography.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
            TextButton(
              onPressed: () {
                if (selectedCount == topics.length) {
                  notifier.clearAllTopics();
                } else {
                  notifier.selectAllTopics(topics);
                }
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                selectedCount == topics.length ? 'Clear All' : 'Select All',
                style: AppTypography.labelMedium.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: topics.map((topic) {
            final isSelected = plan.selectedTopics.contains(topic);
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => notifier.toggleTopic(topic),
                borderRadius: BorderRadius.circular(8),
                child: Ink(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primaryLight.withValues(alpha: 0.3) : AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? AppColors.primary : AppColors.border,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(Icons.check_rounded, size: 16, color: AppColors.primaryDark),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        topic,
                        style: AppTypography.bodyMedium.copyWith(
                          color: isSelected ? AppColors.primaryDark : AppColors.textPrimary,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (selectedCount == 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              'Select at least one topic.',
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStep7Review(StudyPlanModel plan) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 7 of 7',
          style: AppTypography.labelMedium.copyWith(color: AppColors.primary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Schedule Preview',
          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),

        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ReviewRow(
                label: 'Study Material',
                value: plan.fileName ?? 'Document',
              ),
              const Divider(height: 24),
              _ReviewRow(
                label: 'Revision Type',
                value: plan.learningModes.map((e) => e.label).join(' + '),
              ),
              const Divider(height: 24),
              _ReviewRow(
                label: 'Study Period',
                value: plan.effectiveStartDate != null
                    ? (plan.totalDays == 1
                        ? '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} ${plan.effectiveStartDate!.year}'
                        : '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} – ${plan.effectiveEndDate!.day} ${_getMonth(plan.effectiveEndDate!.month)} ${plan.effectiveEndDate!.year}')
                    : '',
              ),
              const Divider(height: 24),
              _ReviewRow(
                label: 'Duration',
                value: plan.totalDays == 1 ? '1 day' : '${plan.totalDays} days',
              ),
              const Divider(height: 24),
              _ReviewRow(
                label: 'Time Window',
                value:
                    '${_formatTime(plan.activeStartHour, plan.activeStartMinute)} – ${_formatTime(plan.activeEndHour, plan.activeEndMinute)} daily',
              ),
              const Divider(height: 24),
              _ReviewRow(
                label: 'Frequency',
                value: 'Every ${plan.intervalMinutes} minutes',
              ),
              const Divider(height: 24),
              _ReviewRow(
                label: 'Notifications',
                value: '${plan.maxNotifications} notifications/day (${plan.totalPlanNotifications} total)',
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatNumber(int number) {
    final str = number.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i != 0) {
        buffer.write(',');
      }
    }
    return buffer.toString().split('').reversed.join('');
  }

  String _formatTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }

  String _getMonth(int m) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[m - 1];
  }

  String _getModeDescription(LearningMode mode) {
    switch (mode) {
      case LearningMode.quiz:
        return 'Test yourself with quick questions.';
      case LearningMode.flashcards:
        return 'Review facts and definitions.';
      case LearningMode.summary:
        return 'Receive short revision summaries.';
      case LearningMode.keyPoints:
        return 'See the most important concepts.';
    }
  }
}

class _ReviewRow extends StatelessWidget {
  final String label;
  final String value;
  const _ReviewRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            style: AppTypography.titleSmall.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
