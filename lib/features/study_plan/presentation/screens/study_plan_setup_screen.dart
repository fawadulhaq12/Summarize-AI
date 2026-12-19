import 'dart:convert';
import 'dart:developer' as developer;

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
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../documents/domain/models/upload_file_info.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../data/repositories/api_study_plan_repository.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/models/study_recommendation.dart';
import '../../domain/services/study_reminders.dart';
import '../../domain/services/study_push.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/services/study_schedule_rules.dart';
import '../providers/study_plan_provider.dart';
import '../providers/study_schedule_clock.dart';
import '../widgets/app_calendar.dart';
import '../widgets/study_recommendation_card.dart';
import '../widgets/study_schedule_number_field.dart';
import '../widgets/study_schedule_review.dart';
import '../widgets/study_time_picker.dart';

final studyMaterialPickerProvider =
    Provider<Future<DocumentPickerResult> Function()>(
      (ref) =>
          () => DocumentPickerService.pickDocument(
            allowedExtensions: DocumentPickerService.studyPlannerExtensions,
            withData: true,
          ),
    );

IconData _getFileIcon(String? fileName) {
  if (fileName == null) return Icons.insert_drive_file_rounded;
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
  if (lower.endsWith('.ppt') || lower.endsWith('.pptx')) {
    return Icons.present_to_all_rounded;
  }
  if (lower.endsWith('.docx') || lower.endsWith('.doc')) {
    return Icons.description_rounded;
  }
  if (lower.endsWith('.txt')) return Icons.text_snippet_rounded;
  return Icons.insert_drive_file_rounded;
}

enum _StudyPlanStep {
  material,
  format,
  period,
  window,
  frequency,
  content,
  review,
}

// Use the router's value-based page key so stacked wizard routes stay independent.
class _StudyPlanRouteKey extends GlobalKey<_StudyPlanSetupScreenState> {
  const _StudyPlanRouteKey(this.pageKey) : super.constructor();

  final ValueKey<String> pageKey;

  @override
  bool operator ==(Object other) =>
      other is _StudyPlanRouteKey && other.pageKey == pageKey;

  @override
  int get hashCode => pageKey.hashCode;
}

class StudyPlanSetupScreen extends ConsumerStatefulWidget {
  final String? documentId;
  final int initialStep;
  final String? documentTitle;
  final String? overview;
  final List<String>? keyPoints;
  final String? sourceType;
  final String? summaryId;
  final String? editPlanId;

  const StudyPlanSetupScreen({
    super.key,
    this.documentId,
    this.initialStep = 0,
    this.documentTitle,
    this.overview,
    this.keyPoints,
    this.sourceType,
    this.summaryId,
    this.editPlanId,
  });

  static Key routeKey(GoRouterState state) => _StudyPlanRouteKey(state.pageKey);

  static Future<bool> onBrowserRouteExit(
    BuildContext context,
    GoRouterState state,
  ) async {
    final wizard = _StudyPlanRouteKey(state.pageKey).currentState;
    if (wizard == null || wizard._allowRouteExit) return true;

    final router = GoRouter.of(context);
    final requested = router.routeInformationProvider.value;
    final current = router.routeInformationParser.restoreRouteInformation(
      router.routerDelegate.currentConfiguration,
    );
    // Router commands and refreshes should retain their existing behavior.
    if (requested.state is RouteInformationState ||
        (requested.uri == current?.uri &&
            jsonEncode(requested.state) == jsonEncode(current?.state))) {
      return true;
    }

    final step = wizard._step;
    if (!wizard._canNavigate(step)) return false;
    if (step == _StudyPlanStep.material) return wizard._confirmExit();
    wizard._goToStep(_StudyPlanStep.values[step.index - 1]);
    return false;
  }

  @override
  ConsumerState<StudyPlanSetupScreen> createState() =>
      _StudyPlanSetupScreenState();
}

class _StudyPlanSetupScreenState extends ConsumerState<StudyPlanSetupScreen>
    with WidgetsBindingObserver {
  late _StudyPlanStep _step;
  int get _currentStep => _step.index;
  late StudyPlanModel _initialPlan;
  bool _stepChangePending = false;
  bool _exitPending = false;
  bool _allowRouteExit = false;
  bool _isProcessing = false;
  bool _isPickingFile = false;
  bool _shortPeriodWarningDismissed = false;
  bool _isCustomMode = false;
  StudyRecommendation? _appliedRecommendation;
  StudyPlanModel? _periodDraft;
  String? _recommendationSettings;
  StudyRecommendationKey? _settingsKey;

  Map<String, dynamic> _draftSettings(StudyPlanModel plan) => {
    'weekdays': plan.weekdays.toList()..sort(),
    'window_start': plan.activeStartHour * 60 + plan.activeStartMinute,
    'window_end': plan.activeEndHour * 60 + plan.activeEndMinute,
    'interval': plan.intervalMinutes,
    'frequency': plan.maxNotifications,
    'items_per_session': plan.itemsPerSession,
    'summary_length': plan.summaryLength,
    'topics': [for (final entry in plan.topicIds.entries) if (plan.selectedTopics.contains(entry.key)) entry.value],
  };

  ProviderListenable<AsyncValue<StudyRecommendation>> _recommendationProvider(StudyRecommendationKey key) {
    final settings = _recommendationSettings;
    if (_settingsKey == key && settings != null) {
      return configuredStudyRecommendationProvider((key: key, settings: settings));
    }
    return studyRecommendationProvider(key);
  }

  void _refreshRecommendation(StudyRecommendationKey key) {
    final settings = _recommendationSettings;
    if (_settingsKey == key && settings != null) {
      ref.invalidate(configuredStudyRecommendationProvider((key: key, settings: settings)));
    } else {
      ref.invalidate(studyRecommendationProvider(key));
    }
  }
  String? _sourceError;
  String? _saveError;
  StudySaveStage? _saveStage;
  UploadFileInfo? _pendingUpload;
  static const _contentWidth = 600.0;
  static const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _step = _StudyPlanStep
        .values[widget.initialStep.clamp(0, _StudyPlanStep.values.length - 1)];
    _initialPlan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (widget.editPlanId != null ||
          widget.summaryId != null ||
          widget.documentId != null) {
        await _loadSource();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    ref.invalidate(studyScheduleTickProvider);
    if (_currentStep == 2) {
      final plan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
      if (_recommendationKey(plan) case final key?) {
        _refreshRecommendation(key);
      }
    }
  }

  StudyRecommendationKey? _recommendationKey(StudyPlanModel plan) {
    final sourceId = plan.documentId;
    final mode = plan.contentType;
    return sourceId == null || mode == null
        ? null
        : (sourceId: sourceId, mode: mode);
  }

  StudyScheduleRules _rules() => StudyScheduleRules(
    ref.read(studyClockProvider)(),
    ref.read(studyScheduleLeadProvider),
  );

  String? _scheduleError(StudyPlanModel plan, int step) {
    if (step < 2) return null;
    final rules = _rules();
    return rules.dateError(plan) ??
        (step >= 3
            ? rules.windowError(
                plan,
                checkFrequency: step >= 4,
                checkQuantity: step >= 5,
              )
            : null);
  }

  Future<void> _loadSource({UploadFileInfo? file}) async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _sourceError = null;
    });
    try {
      final notifier = ref.read(
        studyPlanSetupNotifierProvider(widget.documentId).notifier,
      );
      final edit = widget.editPlanId;
      if (edit != null) {
        await notifier.loadPlan(edit);
        if (mounted) {
          _initialPlan = ref.read(
            studyPlanSetupNotifierProvider(widget.documentId),
          );
        }
      } else {
        await notifier.prepareSource(
          file: file,
          documentId: file == null ? widget.documentId : null,
          summaryId: file == null ? widget.summaryId : null,
        );
      }
      if (mounted) setState(() => _pendingUpload = null);
    } catch (error) {
      if (mounted) {
        setState(() {
          _sourceError = _failureMessage(
            error,
            'We couldn’t prepare your study material. Please try again.',
          );
          _step = _StudyPlanStep.material;
        });
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  String _failureMessage(Object error, String fallback) {
    if (error is StudyPlanAuthException) return error.toString();
    if (error is StudyPlanRequestException) return error.message;
    developer.log(
      'Unexpected study plan failure (${error.runtimeType})',
      name: 'StudyPlanSetup',
    );
    return fallback;
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.of(context).error,
      ),
    );
  }

  bool _canNavigate(_StudyPlanStep from) =>
      mounted &&
      _step == from &&
      !_stepChangePending &&
      !_isProcessing &&
      !_isPickingFile &&
      !_exitPending;

  void _goToStep(_StudyPlanStep step) {
    final plan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
    if (_step == _StudyPlanStep.period) _periodDraft = plan;
    if (step == _StudyPlanStep.period && _settingsKey != _recommendationKey(plan)) {
      _recommendationSettings = null;
      _settingsKey = null;
    }
    if (step == _StudyPlanStep.period && _step.index > step.index && _periodDraft != null) {
      final previous = _draftSettings(_periodDraft!);
      final current = _draftSettings(plan);
      final key = _recommendationKey(plan);
      final changes = <String, dynamic>{
        if (_settingsKey == key && _recommendationSettings != null)
          ...Map<String, dynamic>.from(jsonDecode(_recommendationSettings!) as Map),
        for (final entry in current.entries)
          if (jsonEncode(entry.value) != jsonEncode(previous[entry.key])) entry.key: entry.value,
      };
      if (changes.isNotEmpty) {
        _settingsKey = _recommendationKey(plan);
        _recommendationSettings = jsonEncode(changes);
      }
    }
    // Keep inputs from overlapping until the new step has rendered.
    _stepChangePending = true;
    setState(() {
      _step = step;
      _saveError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _stepChangePending = false;
    });
  }

  String? _stepScheduleError(
    StudyPlanModel plan,
    _StudyPlanStep step, [
    StudySchedulePreview? preview,
  ]) {
    if (step.index < _StudyPlanStep.frequency.index) {
      return _scheduleError(plan, step.index);
    }
    final available =
        preview ??
        _rules().preview(
          plan,
          checkQuantity: step.index >= _StudyPlanStep.content.index,
        );
    return available.error ??
        (available.needsConfirmation(plan)
            ? 'Review and confirm the available sessions in Step 5.'
            : null);
  }

  bool _hasStepInputs(StudyPlanModel plan, _StudyPlanStep step) {
    if (step == _StudyPlanStep.material) {
      return plan.documentId?.isNotEmpty == true &&
          _pendingUpload == null &&
          _sourceError == null;
    }
    if (step == _StudyPlanStep.format) return plan.contentType != null;
    if (step.index >= _StudyPlanStep.content.index) {
      return plan.contentType != null && plan.selectedTopics.isNotEmpty;
    }
    return true;
  }

  void _nextStep(_StudyPlanStep from) {
    if (!_canNavigate(from) || from == _StudyPlanStep.review) return;
    final plan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
    if (!_hasStepInputs(plan, from)) return;
    if (_stepScheduleError(plan, from) case final error?) {
      _showError(error);
      return;
    }
    _goToStep(_StudyPlanStep.values[from.index + 1]);
  }

  Future<void> _prevStep(_StudyPlanStep from) async {
    if (!_canNavigate(from)) return;
    if (from != _StudyPlanStep.material) {
      _goToStep(_StudyPlanStep.values[from.index - 1]);
      return;
    }
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    if (router == null && !navigator.canPop()) return;
    if (!await _confirmExit() || !mounted) return;
    if (router != null && router.canPop()) {
      router.pop();
    } else if (navigator.canPop()) {
      navigator.pop();
    } else {
      router?.goNamed(RouteNames.study);
    }
  }

  Future<bool> _confirmExit() async {
    if (_exitPending) return false;
    _exitPending = true;
    final plan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
    if (!identical(plan, _initialPlan) || _pendingUpload != null) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your unsaved study plan settings will be lost.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Keep Editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (!mounted || discard != true) {
        _exitPending = false;
        return false;
      }
    }
    _allowRouteExit = true;
    return true;
  }

  Future<void> _pickFile() async {
    if (_isProcessing || _isPickingFile) return;
    _isPickingFile = true;
    try {
      final result = await ref.read(studyMaterialPickerProvider)();
      if (!mounted || result.isCancelled) return;
      final file = result.file;
      final pickerError = result.userErrorMessage ?? file?.errorMessage;
      if (pickerError != null) {
        _showError(pickerError);
        return;
      }
      if (file == null || !file.isValid || file.bytes?.isNotEmpty != true) {
        _showError(
          'Could not read that file. Choose a supported document and try again.',
        );
        return;
      }
      _pendingUpload = file;
      await _loadSource(file: file);
    } finally {
      _isPickingFile = false;
    }
  }

  Future<void> _handleSavePlan() async {
    if (!_canNavigate(_StudyPlanStep.review)) return;
    final notifier = ref.read(
      studyPlanSetupNotifierProvider(widget.documentId).notifier,
    );
    final config = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
    if (_scheduleError(config, 6) case final error?) {
      setState(() => _saveError = error);
      return;
    }
    final enabled = ref.read(notificationPreferenceProvider);
    final timer = Stopwatch()..start();
    void showStage(StudySaveStage stage) {
      if (!mounted || _saveStage == stage) return;
      developer.log(
        '${stage.name} after ${timer.elapsedMilliseconds} ms',
        name: 'StudyPlanSetup',
      );
      setState(() => _saveStage = stage);
    }

    setState(() {
      _isProcessing = true;
      _saveError = null;
      _saveStage = StudySaveStage.validating;
    });
    try {
      var chromeRegistered = false;
      if (enabled && config.notificationsEnabled && studyPushSupported) {
        final owner = ref.read(authNotifierProvider).valueOrNull?.id;
        if (owner != null) {
          try {
            await enableStudyPush(ref.read(dioClientProvider).dio, owner);
            chromeRegistered = true;
          } catch (_) {
            // Saving the plan remains available when browser delivery is unavailable.
          }
        }
      }
      if (enabled && config.notificationsEnabled && StudyReminders.supported) {
        if (!await StudyReminders.requestPermission()) {
          if (mounted) {
            setState(
              () => _saveError =
                  'Android notification permission is off. Enable it or turn off reminders in the preview.',
            );
          }
          return;
        }
      }
      final success = await notifier.savePlan(onStage: showStage);
      if (!mounted) return;
      if (!success) {
        setState(
          () => _saveError =
              config.validationErrorMessage ??
              'Check your study schedule and try again.',
        );
        return;
      }
      var message = widget.editPlanId == null
          ? 'Study plan created.'
          : 'Study plan updated.';
      if (enabled && config.notificationsEnabled && StudyReminders.supported) {
        showStage(StudySaveStage.scheduling);
        try {
          final events = await ref.read(calendarEventsProvider.future);
          if (!mounted) return;
          final now = _rules().now;
          final missed = notifier.savedSchedule.any(
            (time) => !time.isAfter(now),
          );
          await StudyReminders.reconcile(events, enabled: enabled);
          message = missed
              ? 'Study plan saved. Some reminder times passed before registration. Edit the plan to reschedule them.'
              : '$message Android reminders scheduled.';
        } catch (_) {
          message =
              'Plan saved. Android reminders could not be registered. Reopen the app to retry.';
        }
      } else if (enabled && config.notificationsEnabled && studyPushSupported) {
        message = chromeRegistered
            ? '$message Chrome study reminders registered.'
            : 'Plan saved. Chrome reminders are unavailable. Check site notification permission and enable reminders in Settings.';
      } else if (config.notificationsEnabled) {
        message = enabled
            ? 'Plan saved. Scheduled sessions are available in the planner. Device reminders require Android.'
            : 'Plan saved. Device reminders are off in Settings.';
      }
      if (!mounted) return;
      developer.log(
        'Completed in ${timer.elapsedMilliseconds} ms',
        name: 'StudyPlanSetup',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      _allowRouteExit = true;
      context.pop();
    } catch (error) {
      if (mounted) {
        setState(
          () => _saveError = _failureMessage(
            error,
            'We couldn’t save your study plan. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _saveStage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_currentStep >= 2) ref.watch(studyScheduleTickProvider);
    final plan = ref.watch(studyPlanSetupNotifierProvider(widget.documentId));
    final notifier = ref.read(
      studyPlanSetupNotifierProvider(widget.documentId).notifier,
    );

    final preview = _currentStep >= 4
        ? _rules().preview(plan, checkQuantity: _currentStep >= 5)
        : const StudySchedulePreview();
    final recommendationKey = _currentStep == 2
        ? _recommendationKey(plan)
        : null;
    final recommendation = recommendationKey == null
        ? null
        : ref.watch(_recommendationProvider(recommendationKey));
    final step = _step;
    final content = switch (step) {
      _StudyPlanStep.material => _buildStep1AddMaterial(plan, notifier),
      _StudyPlanStep.format => _buildStep2RevisionFormat(plan, notifier),
      _StudyPlanStep.period => _buildStep3StudyPeriod(
        plan,
        notifier,
        recommendation,
        recommendationKey,
      ),
      _StudyPlanStep.window => _buildStep4TimeWindow(plan, notifier),
      _StudyPlanStep.frequency => _buildStep5Frequency(plan, notifier, preview),
      _StudyPlanStep.content => _buildStep6Configuration(plan, notifier),
      _StudyPlanStep.review => _buildStep7Review(plan, preview),
    };

    final isLastStep = step == _StudyPlanStep.review;
    final wrapScheduleActions =
        (_currentStep == 4 || _currentStep == 5 || isLastStep) &&
        MediaQuery.textScalerOf(context).scale(16) > 16;

    final scheduleError = _stepScheduleError(plan, step, preview);
    final capacityShortfall = _currentStep >= 4 &&
        plan.requiredLearningSlots > preview.sessionCount * plan.itemsPerSession;
    final canProceed =
        scheduleError == null && _hasStepInputs(plan, step) && !_isProcessing;

    final scaffold = AppScaffold(
      backgroundColor: AppColors.of(context).background,
      appBar: AppTransparentAppBar(
        title: 'Create Study Plan',
        fallbackRouteName: RouteNames.study,
        onBackPressed: () => _prevStep(step),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            border: Border(
              top: BorderSide(color: AppColors.of(context).border),
            ),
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
                          onPressed: canProceed ? () => _nextStep(step) : null,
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
                        wrapLabel: wrapScheduleActions,
                        onPressed: _isProcessing ? null : () => _prevStep(step),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        label: isLastStep
                            ? (widget.editPlanId == null
                                  ? 'Create Study Plan'
                                  : 'Save Changes')
                            : 'Continue',
                        wrapLabel: wrapScheduleActions,
                        isLoading: _isProcessing && !isLastStep,
                        onPressed: canProceed
                            ? (isLastStep
                                  ? _handleSavePlan
                                  : () => _nextStep(step))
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
            color: AppColors.of(context).surface,
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_StudyPlanStep.values.length, (index) {
                final isActive = index <= _currentStep;
                return Expanded(
                  child: Container(
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: isActive
                          ? AppColors.primary
                          : AppColors.of(context).border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
          ),

          if (isLastStep && (_saveStage != null || _saveError != null))
            _buildSaveFeedback(canProceed),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _contentWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      content,
                      if (_currentStep >= 4 && !isLastStep && plan.requiredLearningSlots > 0)
                        _buildCapacityFeedback(plan, preview),
                      if (_sourceError case final message?
                          when _currentStep == 0)
                        AppErrorView(
                          title: 'Couldn’t open study material',
                          message: _pendingUpload == null
                              ? message
                              : '${_pendingUpload!.name}\n$message',
                          retryLabel: 'Retry',
                          onRetry: () => _loadSource(file: _pendingUpload),
                        ),
                      if (scheduleError != null &&
                          scheduleError != _saveError &&
                          _currentStep != 4 &&
                          !(capacityShortfall && scheduleError.startsWith('Your schedule provides')) &&
                          plan.effectiveStartDate != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.md),
                          child: Text(
                            scheduleError,
                            style: AppTypography.of(context).bodySmall!
                                .copyWith(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                          ),
                        ),
                      if (_currentStep == 2) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Study Days',
                          style: AppTypography.of(context).titleSmall!,
                        ),
                        Wrap(
                          spacing: AppSpacing.xs,
                          children: [
                            for (var i = 0; i < _dayNames.length; i++)
                              FilterChip(
                                label: Text(_dayNames[i]),
                                selected: plan.applicableWeekdays.contains(i + 1) && plan.weekdays.contains(i + 1),
                                onSelected: !plan.applicableWeekdays.contains(i + 1) ? null : (_) => notifier.toggleWeekday(i + 1),
                              ),
                          ],
                        ),
                      ],
                      if (isLastStep)
                        SwitchListTile(
                          title: const Text('Study reminders'),
                          value: plan.notificationsEnabled,
                          onChanged: _isProcessing
                              ? null
                              : notifier.setNotificationsEnabled,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _prevStep(step);
      },
      child: scaffold,
    );
  }

  Widget _buildSaveFeedback(bool canRetry) {
    final message = switch (_saveStage) {
      StudySaveStage.validating => 'Validating your study plan…',
      StudySaveStage.pending => 'Waiting to prepare your study plan…',
      StudySaveStage.preparing => 'Preparing your learning content…',
      StudySaveStage.organizing => 'Organizing revision sessions…',
      StudySaveStage.saving => 'Saving your study plan…',
      StudySaveStage.updating => 'Updating your study plan…',
      StudySaveStage.scheduling => 'Scheduling notifications…',
      null => _saveError!,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _contentWidth),
          child: Semantics(
            liveRegion: true,
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.xs,
                children: [
                  Text(message, style: AppTypography.of(context).bodyMedium!),
                  if (_saveStage != null)
                    const LinearProgressIndicator()
                  else if (canRetry)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: _handleSavePlan,
                        child: const Text('Retry'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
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
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).primaryAccent),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Add Study Material',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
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
                  color: AppColors.of(context).primaryAccent,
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
                        style: AppTypography.of(
                          context,
                        ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        plan.fileSize != null
                            ? '${(plan.fileSize! / 1024 / 1024).toStringAsFixed(1)} MB'
                            : 'Ready to use',
                        style: AppTypography.of(context).bodyMedium!.copyWith(
                          color: AppColors.of(context).textSecondary,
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
                      onPressed: _isProcessing || widget.editPlanId != null
                          ? null
                          : _pickFile,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.of(context).primaryAccent,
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
                      onPressed: _isProcessing || widget.editPlanId != null
                          ? null
                          : () {
                              setState(() {
                                _pendingUpload = null;
                                _sourceError = null;
                              });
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
                        foregroundColor: AppColors.of(context).error,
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
            onTap: _isProcessing || widget.editPlanId != null
                ? null
                : _pickFile,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: AppColors.of(context).surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.of(context).border,
                  style: BorderStyle.solid,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.upload_file_rounded,
                    size: 48,
                    color: AppColors.of(context).primaryAccent,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Upload Study Material',
                    style: AppTypography.of(
                      context,
                    ).titleMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'PDF, PPTX, DOCX, TXT',
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.of(context).border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Browse Files',
                      style: AppTypography.of(
                        context,
                      ).labelMedium!.copyWith(fontWeight: FontWeight.w600),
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
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).primaryAccent),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'What would you like to receive?',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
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
            final isSelected = plan.contentType == mode;
            return InkWell(
              onTap: () => notifier.selectContentType(mode),
              borderRadius: BorderRadius.circular(12),
              child: Semantics(
                key: ValueKey('study-format-${mode.name}'),
                selected: isSelected,
                inMutuallyExclusiveGroup: true,
                button: true,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.of(context).primaryLight
                        : AppColors.of(context).surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.of(context).border,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        mode.icon,
                        color: isSelected
                            ? AppColors.of(context).primaryDarkAccent
                            : AppColors.of(context).textSecondary,
                        size: 32,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        mode.label,
                        style: AppTypography.of(context).titleSmall!.copyWith(
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: isSelected
                              ? AppColors.of(context).primaryDarkAccent
                              : AppColors.of(context).textPrimary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getModeDescription(mode),
                        style: AppTypography.of(context).bodySmall!.copyWith(
                          color: isSelected
                              ? AppColors.of(
                                  context,
                                ).primaryDarkAccent.withValues(alpha: 0.8)
                              : AppColors.of(context).textSecondary,
                          fontSize: 11,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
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
    AsyncValue<StudyRecommendation>? recommendationState,
    StudyRecommendationKey? recommendationKey,
  ) {
    final rules = _rules();
    final recommendation = recommendationState?.valueOrNull;
    final proposed = recommendation?.schedule;
    final days = proposed?.duration;
    final words = recommendation?.wordCount ?? plan.wordCount;
    final loading = recommendationState?.isLoading ?? false;
    void applyRecommendation() {
      if (recommendation == null || proposed == null) return;
      if (!notifier.applyRecommendation(recommendation)) {
        if (recommendationKey != null) {
          _refreshRecommendation(recommendationKey);
        }
        _showError(
          'The suggested schedule is no longer available. Review the refreshed recommendation or choose times manually.',
        );
        return;
      }
      setState(() {
        _appliedRecommendation = recommendation;
        _isCustomMode = false;
        _shortPeriodWarningDismissed = false;
      });
    }

    final isCustom =
        _isCustomMode ||
        (plan.totalDays != 1 &&
            plan.totalDays != 7 &&
            plan.totalDays != 14 &&
            plan.totalDays != 30);

    final isUsingRecommended =
        proposed != null &&
        _appliedRecommendation?.sourceId == plan.documentId &&
        _appliedRecommendation?.contentType == plan.contentType &&
        _appliedRecommendation?.schedule?.matches(plan) == true &&
        proposed.matches(plan);

    final baseStart = plan.effectiveStartDate ?? rules.today;
    bool canApplyDuration(int days) =>
        rules.allowsDate(baseStart) &&
        rules.allowsDate(StudyScheduleRules.endForDuration(baseStart, days));

    void applyDuration(int days) {
      setState(() => _isCustomMode = false);
      notifier.setDateRange(
        baseStart,
        StudyScheduleRules.endForDuration(baseStart, days),
      );
    }

    // Preset configurations
    final presets = [
      {
        'label': days == 1 ? '1 Day · Recommended' : '1 Day',
        'days': 1,
        'isSelected':
            !isCustom && plan.effectiveEndDate != null && plan.totalDays == 1,
        'onTap': () => applyDuration(1),
      },
      {
        'label': days == 7 ? '1 Week · Recommended' : '1 Week',
        'days': 7,
        'isSelected': !isCustom && plan.totalDays == 7,
        'onTap': () => applyDuration(7),
      },
      {
        'label': days == 14 ? '2 Weeks · Recommended' : '2 Weeks',
        'days': 14,
        'isSelected': !isCustom && plan.totalDays == 14,
        'onTap': () => applyDuration(14),
      },
      {
        'label': days == 30 ? '1 Month · Recommended' : '1 Month',
        'days': 30,
        'isSelected': !isCustom && plan.totalDays == 30,
        'onTap': () => applyDuration(30),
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
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).primaryAccent),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Choose your study period',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Select how long you want to spread your revision.',
          style: AppTypography.of(
            context,
          ).bodyMedium!.copyWith(color: AppColors.of(context).textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),

        // Document Workload Context Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.of(context).border),
          ),
          child: Row(
            children: [
              Icon(
                _getFileIcon(plan.fileName),
                size: 20,
                color: AppColors.of(context).primaryAccent,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${plan.fileName ?? plan.documentTitle ?? "Document"}'
                  '${words == null ? '' : ' • ${_formatNumber(words)} extracted words'}',
                  style: AppTypography.of(context).bodySmall!.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.of(context).textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        StudyRecommendationCard(
          recommendation: recommendation,
          loading: loading,
          applied: isUsingRecommended,
          onApply: applyRecommendation,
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
            final days = preset['days'] as int;
            final available = days < 0 || canApplyDuration(days);

            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: available ? onTap : null,
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primaryDark
                        : AppColors.of(context).surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primaryDark
                          : AppColors.of(context).border,
                      width: 1.2,
                    ),
                  ),
                  child: Text(
                    label,
                    style: AppTypography.of(context).labelMedium!.copyWith(
                      color: available
                          ? (isSelected
                                ? Colors.white
                                : AppColors.of(context).textPrimary)
                          : Theme.of(context).disabledColor,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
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
          firstDate: rules.today,
          lastDate: StudyScheduleRules.day(rules.today, 365),
          selectableDay: rules.allowsDate,
          currentDate: rules.today,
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
              color: AppColors.of(context).primaryLight.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_month_rounded,
                  color: AppColors.of(context).primaryDarkAccent,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Study period',
                        style: AppTypography.of(context).labelMedium!.copyWith(
                          color: AppColors.of(context).textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        plan.endDate == null
                            ? '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} ${plan.effectiveStartDate!.year} → Select an end date'
                            : (plan.totalDays == 1
                                  ? '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} ${plan.effectiveStartDate!.year}'
                                  : '${plan.effectiveStartDate!.day} ${_getMonth(plan.effectiveStartDate!.month)} ${plan.effectiveStartDate!.year} → ${plan.effectiveEndDate!.day} ${_getMonth(plan.effectiveEndDate!.month)} ${plan.effectiveEndDate!.year}'),
                        style: AppTypography.of(context).titleSmall!.copyWith(
                          color: AppColors.of(context).primaryDarkAccent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: plan.endDate == null
                        ? AppColors.of(context).textSecondary
                        : AppColors.primaryDark,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    plan.endDate == null
                        ? 'Selecting...'
                        : (plan.totalDays == 1
                              ? '1 day'
                              : '${plan.totalDays} days'),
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
        if (days != null &&
            days > 3 &&
            plan.effectiveEndDate != null &&
            plan.totalDays < (days / 2).round() &&
            !_shortPeriodWarningDismissed) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.of(context).warning.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.of(context).warning.withValues(alpha: 0.4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.of(context).warning,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This is a short period for the document. You can keep ${plan.totalDays} days and customize the workload.',
                        style: AppTypography.of(context).bodySmall!.copyWith(
                          color: AppColors.of(context).textPrimary,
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
                        style: TextStyle(
                          color: AppColors.of(context).textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: !loading ? applyRecommendation : null,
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
                        'Use Recommended $days days',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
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
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).primaryAccent),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'When should we send notifications?',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xl),
        Row(
          children: [
            Expanded(
              child: _buildTimePickerBox(
                context: context,
                plan: plan,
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
            Icon(
              Icons.arrow_forward_rounded,
              color: AppColors.of(context).textSecondary,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: _buildTimePickerBox(
                context: context,
                plan: plan,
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
              color: AppColors.of(context).primaryLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.access_time_filled_rounded,
                  color: AppColors.of(context).primaryDarkAccent,
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    'Study window: ${plan.windowDurationLabel}${_rules().remainingTodayMinutes(plan) == null ? '' : '\nToday remaining: ${StudyPlanModel.durationLabel(_rules().remainingTodayMinutes(plan)!)}'}',
                    style: AppTypography.of(context).titleSmall!.copyWith(
                      color: AppColors.of(context).primaryDarkAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.of(context).error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.of(context).error,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'End time must be after start time.',
                  style: AppTypography.of(context).titleSmall!.copyWith(
                    color: AppColors.of(context).error,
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
    required StudyPlanModel plan,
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
        final time = await showDialog<TimeOfDay>(
          context: context,
          builder: (_) => StudyTimePicker(
            plan: plan,
            isStart: label == 'FROM',
            initialTime: TimeOfDay(hour: hour, minute: minute),
          ),
        );
        if (mounted &&
            time != null &&
            _rules().allowsTime(
              plan,
              time.hour * 60 + time.minute,
              isStart: label == 'FROM',
            )) {
          onChanged(time);
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.of(context).surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.of(context).border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTypography.of(context).labelMedium!.copyWith(
                color: AppColors.of(context).textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              timeStr,
              style: AppTypography.of(
                context,
              ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep5Frequency(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
    StudySchedulePreview preview,
  ) {
    final count = plan.maxNotifications;
    final canIncrease =
        count > 0 && count < StudyPlanModel.maxDailyNotifications;
    final unit = plan.customIntervalUnit;
    final needsConfirmation = preview.needsConfirmation(plan);
    final todayOnly =
        plan.totalDays == 1 && plan.effectiveStartDate == _rules().today;
    final feedback =
        preview.error ??
        (needsConfirmation
            ? 'Only ${preview.sessionCount} reminders fit. Confirm or adjust the study window.${todayOnly ? ' You can also choose tomorrow.' : ''}'
            : preview.isPartial(plan)
            ? 'Planned reminders confirmed.'
            : 'Reminders will be at least ${plan.intervalMinutes} minutes apart, with up to $count each day.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 5 of 7',
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).primaryAccent),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'How often should we notify you?',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xl),

        Text(
          'Minimum time between reminders',
          style: AppTypography.of(
            context,
          ).titleSmall!.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [...StudyScheduleRules.intervalOptions, null].map((mins) {
            final isSelected = mins == null
                ? unit != null
                : unit == null && plan.intervalMinutes == mins;
            return Semantics(
              selected: isSelected,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: mins == null
                      ? notifier.selectCustomInterval
                      : () => notifier.setIntervalMinutes(mins),
                  borderRadius: BorderRadius.circular(12),
                  child: Ink(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.of(context).surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.of(context).border,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      mins == null
                          ? 'Custom'
                          : (mins == 60 ? '1 hour' : '$mins min'),
                      style: AppTypography.of(context).titleSmall!.copyWith(
                        color: isSelected
                            ? Colors.white
                            : AppColors.of(context).textPrimary,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        if (unit != null) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: StudyScheduleNumberField(
                  key: const ValueKey('custom-interval-input'),
                  label: 'Interval',
                  value: plan.customIntervalInput,
                  onChanged: notifier.setCustomIntervalInput,
                  style: AppTypography.of(context).bodyMedium!,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              DropdownButton<StudyIntervalUnit>(
                key: const ValueKey('custom-interval-unit'),
                value: unit,
                onChanged: (unit) {
                  if (unit != null) notifier.setCustomIntervalUnit(unit);
                },
                items: [
                  for (final option in StudyIntervalUnit.values)
                    DropdownMenuItem(value: option, child: Text(option.label)),
                ],
              ),
            ],
          ),
        ],

        const SizedBox(height: AppSpacing.xl),

        Text(
          'Maximum notifications per day',
          style: AppTypography.of(
            context,
          ).titleSmall!.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.of(context).border, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: plan.maxNotifications > 1
                      ? () => notifier.setMaxNotifications(
                          plan.maxNotifications - 1,
                        )
                      : null,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      Icons.remove_rounded,
                      color: plan.maxNotifications > 1
                          ? AppColors.of(context).primaryAccent
                          : AppColors.of(
                              context,
                            ).textSecondary.withValues(alpha: 0.3),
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
                    vertical: BorderSide(
                      color: AppColors.of(context).border,
                      width: 1.5,
                    ),
                  ),
                ),
                child: StudyScheduleNumberField(
                  key: const ValueKey('daily-notification-count'),
                  label: 'Maximum notifications per day',
                  value: plan.notificationCountText,
                  onChanged: notifier.setNotificationCountInput,
                  style: AppTypography.of(
                    context,
                  ).titleMedium!.copyWith(fontWeight: FontWeight.w700),
                  compact: true,
                ),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: canIncrease
                      ? () => notifier.setMaxNotifications(
                          plan.maxNotifications + 1,
                        )
                      : null,
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(10),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      Icons.add_rounded,
                      color: canIncrease
                          ? AppColors.of(context).primaryAccent
                          : Theme.of(context).disabledColor,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        _buildSessionStats(plan, preview),
        if (plan.contentType != null) ...[
          const SizedBox(height: AppSpacing.md),
          if (plan.contentType == LearningMode.summary)
            _buildDropdown(label: 'Summary length', options: const ['Short', 'Medium', 'Detailed'], value: plan.summaryLength, onChanged: (value) { if (value != null) notifier.setSummaryLength(value); })
          else
            _buildDropdown(
              label: '${plan.contentType == LearningMode.quiz ? 'Questions' : plan.contentType == LearningMode.flashcards ? 'Flashcards' : 'Key points'} per reminder',
              options: ({3, 5, 10, 15, 20, if (plan.contentType != LearningMode.keyPoints) 50, plan.itemsPerSession}.toList()..sort()).map((count) => '$count').toList(),
              value: '${plan.itemsPerSession}',
              onChanged: (value) {
                final count = int.tryParse(value ?? '');
                if (count == null) return;
                switch (plan.contentType) {
                  case LearningMode.quiz: notifier.setQuizQuestionCount(count);
                  case LearningMode.flashcards: notifier.setFlashcardCount(count);
                  case LearningMode.keyPoints: notifier.setKeyPointCount(count);
                  default: break;
                }
              },
            ),
        ],

        const SizedBox(height: AppSpacing.xl),

        if (preview.error != null || needsConfirmation)
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.of(context).warning.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.of(context).warning.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.of(context).warning,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        feedback,
                        style: AppTypography.of(context).bodyMedium!.copyWith(
                          color: AppColors.of(context).textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (needsConfirmation) ...[
                  const SizedBox(height: AppSpacing.md),
                  AppButton.outline(
                    label:
                        'Confirm ${preview.sessionCount} ${preview.sessionCount == 1 ? 'session' : 'sessions'}',
                    wrapLabel: true,
                    onPressed: () =>
                        notifier.confirmAvailableSessions(preview.timestamps),
                  ),
                ],
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.of(context).success.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.of(context).success.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppColors.of(context).success,
                  size: 20,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    feedback,
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).textPrimary,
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

  Widget _buildSessionStats(StudyPlanModel plan, StudySchedulePreview preview) {
    final style = AppTypography.of(context).bodySmall!.copyWith(
      color: AppColors.of(context).textSecondary,
      fontWeight: FontWeight.w500,
    );
    if (preview.sessionCount == 0) {
      return Text('No future sessions currently fit.', style: style);
    }
    final first = preview.slots.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        Text(
          '${preview.sessionCount} planned reminders across ${preview.validDays} study ${preview.validDays == 1 ? 'day' : 'days'}',
          style: style,
        ),
        Text(
          'First: ${MaterialLocalizations.of(context).formatShortMonthDay(first)} · ${TimeOfDay.fromDateTime(first).format(context)}',
          style: style,
        ),
      ],
    );
  }

  Widget _buildStep6Configuration(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    final quizCounts = {3, 5, 10, 20, 50, plan.quizQuestionCount}.toList()
      ..sort();
    final keyPointCounts = {5, 10, 15, 20, plan.keyPointCount}.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 6 of 7',
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).primaryAccent),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Configure Generated Content',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),

        if (plan.contentType == LearningMode.quiz)
          _buildConfigSection(
            title: 'Quiz Settings',
            children: [
              _buildDropdown(
                label: 'Number of Questions',
                options: quizCounts.map((count) => '$count Questions').toList(),
                value: '${plan.quizQuestionCount} Questions',
                onChanged: (val) {
                  if (val != null) {
                    notifier.setQuizQuestionCount(
                      int.parse(val.split(' ').first),
                    );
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Keep selected difficulty'),
                subtitle: const Text('Override adaptive difficulty for this plan.'),
                value: plan.difficultyLocked,
                onChanged: notifier.setDifficultyLocked,
              ),
              const SizedBox(height: AppSpacing.md),
              _buildDropdown(
                label: 'Question Type',
                options: [
                  'Single-Answer Multiple Choice',
                  'Multiple-Answer Multiple Choice',
                  'True / False',
                ],
                value: plan.quizQuestionType,
                onChanged: (val) {
                  if (val != null) notifier.setQuizQuestionType(val);
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              _buildTopicsSelector(plan, notifier),
            ],
          ),

        if (plan.contentType == LearningMode.flashcards)
          _buildConfigSection(
            title: 'Flashcard Settings',
            children: [
              _buildFlashcardCountSelector(plan, notifier),
              const SizedBox(height: AppSpacing.xl),
              _buildTopicsSelector(plan, notifier),
            ],
          ),

        if (plan.contentType == LearningMode.summary)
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

        if (plan.contentType == LearningMode.keyPoints)
          _buildConfigSection(
            title: 'Key Point Settings',
            children: [
              _buildDropdown(
                label: 'Key points per notification',
                options: keyPointCounts
                    .map((count) => '$count points')
                    .toList(),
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
        color: AppColors.of(context).surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.of(context).border),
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
          style: AppTypography.of(
            context,
          ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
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
    final selectedValue = (value != null && options.contains(value))
        ? value
        : options.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).textSecondary),
        ),
        const SizedBox(height: 6),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.of(context).surface,
            border: Border.all(color: AppColors.of(context).border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: selectedValue,
              icon: Icon(
                Icons.expand_more_rounded,
                color: AppColors.of(context).textSecondary,
                size: 20,
              ),
              dropdownColor: AppColors.of(context).surface,
              borderRadius: BorderRadius.circular(12),
              items: options
                  .map(
                    (e) => DropdownMenuItem(
                      value: e,
                      child: Text(
                        e,
                        style: AppTypography.of(context).bodyMedium!.copyWith(
                          color: AppColors.of(context).textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged ?? (_) {},
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFlashcardCountSelector(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Flashcards to Generate',
          style: AppTypography.of(
            context,
          ).titleSmall!.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Creates a reusable notification pool.',
          style: AppTypography.of(
            context,
          ).bodySmall!.copyWith(color: AppColors.of(context).textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: ({10, 20, 30, 50, plan.flashcardCount}.toList()..sort())
              .map((count) {
                final isSelected = plan.flashcardCount == count;
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => notifier.setFlashcardCount(count),
                    borderRadius: BorderRadius.circular(12),
                    child: Ink(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.of(context).surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.of(context).border,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        '$count cards',
                        style: AppTypography.of(context).titleSmall!.copyWith(
                          color: isSelected
                              ? Colors.white
                              : AppColors.of(context).textPrimary,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                );
              })
              .toList(),
        ),
      ],
    );
  }

  Widget _buildTopicsSelector(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    final topics = plan.availableTopics;
    final selectedCount = plan.selectedTopics.length;
    final labels = topics.map(_topicLabel).toList();
    final referenceCounts = <String, int>{};
    for (final label in labels) {
      if (label.reference case final reference?) {
        referenceCounts.update(
          reference,
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Concept Focus',
                    style: AppTypography.of(
                      context,
                    ).titleSmall!.copyWith(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '$selectedCount of ${topics.length} selected',
                    style: AppTypography.of(context).bodySmall!.copyWith(
                      color: AppColors.of(context).textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (topics.isNotEmpty)
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.topEnd,
                  child: TextButton(
                    onPressed: () {
                      if (selectedCount == topics.length) {
                        notifier.clearAllTopics();
                      } else {
                        notifier.selectAllTopics(topics);
                      }
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      selectedCount == topics.length
                          ? 'Clear All'
                          : 'Select All',
                      textAlign: TextAlign.center,
                      style: AppTypography.of(context).labelMedium!.copyWith(
                        color: AppColors.of(context).primaryAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (var index = 0; index < topics.length; index++) ...[
          if (index > 0) const SizedBox(height: AppSpacing.sm),
          _buildTopicTile(
            title: labels[index].title,
            reference:
                (referenceCounts[labels[index].reference] ?? 0) > 1 &&
                    labels[index].section != null
                ? '${labels[index].reference} · Section ${labels[index].section}'
                : labels[index].reference,
            selected: plan.selectedTopics.contains(topics[index]),
            onPressed: () => notifier.toggleTopic(topics[index]),
          ),
        ],
        if (topics.isEmpty || selectedCount == 0)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              topics.isEmpty
                  ? 'No source sections are available.'
                  : 'Select at least one topic.',
              style: AppTypography.of(context).bodySmall!.copyWith(
                color: AppColors.of(context).error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }

  static final _sectionLabel = RegExp(r'^(.+?) · (\d+) — (.*)$', dotAll: true);
  static final _pageOrSlide = RegExp(
    r'^((?:Page|Slide)\s+\d+)\b(?:\s*[:–—-]\s*|\s+)?(.*)$',
    dotAll: true,
  );

  ({String title, String? reference, String? section}) _topicLabel(
    String label,
  ) {
    final parts = _sectionLabel.firstMatch(label);
    final heading = parts?[1] ?? label;
    final section = parts?[2];
    final excerpt = parts?[3]?.trim() ?? '';
    final location = _pageOrSlide.firstMatch(heading);
    if (location != null) {
      final reference = location[1]!;
      final name = location[2]!.trim();
      final excerptLocation = _pageOrSlide.firstMatch(excerpt);
      final description = excerptLocation?[1] == reference
          ? excerptLocation![2]!.trim()
          : excerpt;
      return (
        title: name.isNotEmpty
            ? name
            : (description.isNotEmpty ? description : 'Source section'),
        reference: reference,
        section: section,
      );
    }
    return (
      title: heading == 'Section' && excerpt.isNotEmpty ? excerpt : heading,
      reference: section == null ? null : 'Section $section',
      section: section,
    );
  }

  Widget _buildTopicTile({
    required String title,
    required String? reference,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Ink(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.of(context).primaryLight.withValues(alpha: 0.3)
                  : AppColors.of(context).surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? AppColors.primary
                    : AppColors.of(context).border,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 16,
                  child: selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: AppColors.of(context).primaryDarkAccent,
                        )
                      : null,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTypography.of(context).bodyMedium!.copyWith(
                          color: selected
                              ? AppColors.of(context).primaryDarkAccent
                              : AppColors.of(context).textPrimary,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      if (reference != null)
                        Text(
                          reference,
                          style: AppTypography.of(context).bodySmall!.copyWith(
                            color: AppColors.of(context).textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep7Review(StudyPlanModel plan, StudySchedulePreview preview) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Step 7 of 7',
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(color: AppColors.of(context).primaryAccent),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Review Study Plan',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.md),

        StudyScheduleReview(
          plan: plan,
          preview: preview,
          onEdit: _isProcessing ? null : (index) => _goToStep(_StudyPlanStep.values[index]),
          coverageDetails: plan.requiredLearningSlots == 0 ? null : _buildCapacityFeedback(plan, preview, inline: true),
        ),
      ],
    );
  }

  Widget _buildCapacityFeedback(StudyPlanModel plan, StudySchedulePreview preview, {bool inline = false}) {
    final available = preview.sessionCount * plan.itemsPerSession;
    final required = plan.requiredLearningSlots;
    final insufficient = available < required;
    final colors = AppColors.of(context);
    final accent = insufficient ? colors.warning : colors.success;
    final preferences = ref.watch(studyCapacityPreferencesProvider).valueOrNull;
    final delivery = preferences == null ? null : preview.deliveryUpperBound(
      enabled: plan.notificationsEnabled && preferences['enabled'] == true,
      dailyLimit: preferences['daily_limit'] as int?,
      quietStart: preferences['quiet_enabled'] == true ? preferences['quiet_start'] as int? : null,
      quietEnd: preferences['quiet_enabled'] == true ? preferences['quiet_end'] as int? : null,
    );
    final details = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$available available · $required estimated minimum',
                style: AppTypography.of(context).bodyMedium?.copyWith(color: accent, fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.xs),
            Text(insufficient
                ? 'The selected source sections and essential material need more review slots. Adjust the schedule or content settings.'
                : 'The planned review slots cover the estimated minimum. Generated material will still be checked for source coverage.',
                style: AppTypography.of(context).bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Text(delivery == null
                ? 'Quiet Hours, account limits and other plans may affect actual notification delivery.'
                : 'Up to $delivery of ${preview.sessionCount} notifications fit current account settings. Other active plans may use shared daily capacity.',
                style: AppTypography.of(context).bodySmall),
            if (insufficient && !inline) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(spacing: AppSpacing.sm, children: [
                TextButton(onPressed: _isProcessing ? null : () => _goToStep(_StudyPlanStep.period), child: const Text('Study dates')),
                if (_currentStep != 4) TextButton(onPressed: _isProcessing ? null : () => _goToStep(_StudyPlanStep.frequency), child: const Text('Notification frequency')),
                if (_currentStep > 5) TextButton(onPressed: _isProcessing ? null : () => _goToStep(_StudyPlanStep.content), child: const Text('Content settings')),
              ]),
            ],
          ],
        );
    if (inline) return details;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: ExpansionTile(
        initiallyExpanded: insufficient,
        tilePadding: EdgeInsets.zero,
        title: Text(insufficient ? 'More learning slots needed' : 'Learning coverage details', style: AppTypography.of(context).titleSmall?.copyWith(color: accent)),
        children: [details],
      ),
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

  String _getMonth(int m) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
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
