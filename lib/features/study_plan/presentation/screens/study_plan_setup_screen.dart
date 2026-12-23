import '../../../../core/widgets/app_feedback.dart';
import 'dart:async';
import '../../../../core/widgets/learning_category_icon.dart';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/services/document_picker_service.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../documents/domain/models/upload_file_info.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../data/repositories/api_study_plan_repository.dart';
import '../../domain/models/study_plan_model.dart';
import '../../domain/models/review_event_model.dart';
import '../../domain/models/study_recommendation.dart';
import '../../domain/services/study_reminders.dart';
import '../../domain/services/study_push.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/services/study_schedule_rules.dart';
import '../providers/study_plan_provider.dart';
import '../providers/study_schedule_clock.dart';
import '../widgets/study_recommendation_card.dart';
import '../widgets/study_material_upload_card.dart';
import '../widgets/study_reminder_frequency.dart';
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
    if (step.index <= wizard._firstAccessibleStep.index) return wizard._confirmExit();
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
  bool _openedFromOriginalSummary = false;
  _StudyPlanStep get _firstAccessibleStep => _openedFromOriginalSummary
      ? _StudyPlanStep.format
      : _StudyPlanStep.material;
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
    'topics': [
      for (final entry in plan.topicIds.entries)
        if (plan.selectedTopics.contains(entry.key)) entry.value,
    ],
  };

  ProviderListenable<AsyncValue<StudyRecommendation>> _recommendationProvider(
    StudyRecommendationKey key,
  ) {
    final settings = _recommendationSettings;
    if (_settingsKey == key && settings != null) {
      return configuredStudyRecommendationProvider((
        key: key,
        settings: settings,
      ));
    }
    return studyRecommendationProvider(key);
  }

  void _refreshRecommendation(StudyRecommendationKey key) {
    final settings = _recommendationSettings;
    if (_settingsKey == key && settings != null) {
      ref.invalidate(
        configuredStudyRecommendationProvider((key: key, settings: settings)),
      );
    } else {
      ref.invalidate(studyRecommendationProvider(key));
    }
  }

  String? _sourceError;
  String? _saveError;
  UploadFileInfo? _pendingUpload;
  int? _uploadPercent;
  bool _extractingMaterial = false;
  static const _contentWidth = 600.0;
  static const _wizardMargin = 20.0;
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
    _warmup?.cancel();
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
      _uploadPercent = null;
      _extractingMaterial = file == null;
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
          onSendProgress: file == null
              ? null
              : (sent, total) {
                  if (!mounted || total <= 0) return;
                  final percent = (sent * 100 ~/ total).clamp(0, 100).toInt();
                  if (percent == _uploadPercent) return;
                  setState(() {
                    _uploadPercent = percent;
                    _extractingMaterial = sent >= total;
                  });
                },
        );
      }
      if (mounted) {
        final fromSummary = file == null &&
            widget.summaryId != null &&
            widget.initialStep == _StudyPlanStep.format.index;
        setState(() {
          _pendingUpload = null;
          if (fromSummary) {
            _openedFromOriginalSummary = true;
            _initialPlan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
          }
        });
        if (fromSummary && _step == _StudyPlanStep.material) {
          _goToStep(_StudyPlanStep.format);
        }
      }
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
    ScaffoldMessenger.of(
      context,
    ).showFeedback(message, tone: FeedbackTone.error);
  }

  bool _canNavigate(_StudyPlanStep from) =>
      mounted &&
      _step == from &&
      !_stepChangePending &&
      !_isProcessing &&
      !_isPickingFile &&
      !_exitPending;

  CancelToken? _warmup;

  void _goToStep(_StudyPlanStep step) {
    _warmup?.cancel();
    _warmup = null;
    final plan = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
    if (_step == _StudyPlanStep.period) _periodDraft = plan;
    if (step == _StudyPlanStep.period &&
        _settingsKey != _recommendationKey(plan)) {
      _recommendationSettings = null;
      _settingsKey = null;
    }
    if (step == _StudyPlanStep.period &&
        _step.index > step.index &&
        _periodDraft != null) {
      final previous = _draftSettings(_periodDraft!);
      final current = _draftSettings(plan);
      final key = _recommendationKey(plan);
      final changes = <String, dynamic>{
        if (_settingsKey == key && _recommendationSettings != null)
          ...Map<String, dynamic>.from(
            jsonDecode(_recommendationSettings!) as Map,
          ),
        for (final entry in current.entries)
          if (jsonEncode(entry.value) != jsonEncode(previous[entry.key]))
            entry.key: entry.value,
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
    if (step == _StudyPlanStep.review && widget.editPlanId == null) {
      final cancelToken = _warmup = CancelToken();
      unawaited(ref.read(studyPlanSetupNotifierProvider(widget.documentId).notifier)
          .warmFirstSession(cancelToken: cancelToken));
    }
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
    final canAdjustContent = step == _StudyPlanStep.frequency &&
        plan.capacityError(available.sessionCount) != null;
    return available.error ??
        (available.needsConfirmation(plan) && !canAdjustContent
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
    if (from.index > _firstAccessibleStep.index) {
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
    if (!notifier.creationUnconfirmed &&
        !notifier.remindersOnlyChanged && _scheduleError(config, 6) != null) {
      final error = _scheduleError(config, 6);
      setState(() => _saveError = error);
      return;
    }
    final enabled = ref.read(notificationPreferenceProvider);
    final timer = Stopwatch()..start();
    setState(() {
      _isProcessing = true;
      _saveError = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final creating = widget.editPlanId == null;
    final owner = ref.read(authNotifierProvider).valueOrNull?.id;
    final browserClient =
        enabled &&
            config.notificationsEnabled &&
            studyPushSupported &&
            owner != null
        ? ref.read(dioClientProvider).dio
        : null;
    Future<StudyPushFailure?> registerBrowser() async {
      if (container.read(authNotifierProvider).valueOrNull?.id != owner ||
          !container.read(notificationPreferenceProvider)) {
        return null;
      }
      try {
        await enableStudyPush(browserClient!, owner!);
        return null;
      } on StudyPushFailure catch (failure) {
        return failure;
      } catch (_) {
        return StudyPushFailure.registrationFailed;
      }
    }

    // Start permission handling from the original button gesture. Report its
    // result separately, once the plan has actually been saved.
    final browserRegistration = browserClient == null
        ? null
        : registerBrowser();
    try {
      final success = await notifier.savePlan();
      if (!mounted) return;
      if (!success) {
        setState(
          () => _saveError =
              config.validationErrorMessage ??
              'Check your study schedule and try again.',
        );
        return;
      }
      if (creating && notifier.savedSchedule.isNotEmpty) {
        ref
            .read(calendarViewNotifierProvider.notifier)
            .selectDate(notifier.savedSchedule.first.toLocal());
      }
      developer.log(
        'Study plan persisted in ${timer.elapsedMilliseconds} ms',
        name: 'StudyPlanSetup',
      );
      messenger.showFeedback(
        creating ? 'Study plan saved.' : 'Study plan updated.',
        tone: FeedbackTone.success,
      );
      if (browserRegistration != null) {
        Future<void> reportBrowser(Future<StudyPushFailure?> pending) async {
          final failure = await pending;
          if (!messenger.mounted ||
              container.read(authNotifierProvider).valueOrNull?.id != owner ||
              !container.read(notificationPreferenceProvider)) {
            return;
          }
          if (failure == null) {
            messenger.resolveFeedback('browser-study-reminders');
            messenger.showFeedback(
              'This browser is registered for study reminders.',
              tone: FeedbackTone.success,
            );
          } else {
            messenger.showFeedback(
              failure.message,
              tone: FeedbackTone.warning,
              title: 'Study reminders aren’t enabled',
              incident: 'browser-study-reminders',
              persistent: true,
              action: failure == StudyPushFailure.unsupported
                  ? null
                  : SnackBarAction(
                      label: 'Retry',
                      onPressed: () =>
                          unawaited(reportBrowser(registerBrowser())),
                    ),
            );
          }
        }

        unawaited(reportBrowser(browserRegistration));
      }
      if (StudyReminders.supported) {
        Future<void> registerAndroid() async {
          try {
            if (container.read(authNotifierProvider).valueOrNull?.id != owner) {
              return;
            }
            if (enabled &&
                config.notificationsEnabled &&
                !await StudyReminders.requestPermission()) {
              messenger.showFeedback(
                'Allow notifications for Summarize AI in Android Settings, then choose Retry.',
                tone: FeedbackTone.warning,
                title: 'Notification permission is off',
                persistent: true,
                incident: 'android-study-reminders',
                action: SnackBarAction(
                  label: 'Retry',
                  onPressed: () => unawaited(registerAndroid()),
                ),
              );
              return;
            }
            final events = enabled
                ? await container.read(calendarEventsProvider.future)
                : <ReviewEventModel>[];
            if (container.read(authNotifierProvider).valueOrNull?.id != owner) {
              return;
            }
            await StudyReminders.reconcile(events, enabled: enabled);
            messenger.resolveFeedback('android-study-reminders');
          } catch (_) {
            messenger.showFeedback(
              'Couldn’t refresh reminders. Your study plan is saved.',
              tone: FeedbackTone.warning,
              title: 'Reminders need attention',
              persistent: true,
              incident: 'android-study-reminders',
              action: SnackBarAction(
                label: 'Retry',
                onPressed: () => unawaited(registerAndroid()),
              ),
            );
          }
        }

        unawaited(registerAndroid());
      }
      _allowRouteExit = true;
      if (creating) {
        context.goNamed(RouteNames.study);
      } else {
        context.pop();
      }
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

    var preview = _currentStep >= 4
        ? _rules().preview(plan, checkQuantity: _currentStep >= 5)
        : const StudySchedulePreview();
    if (_currentStep == 6 && notifier.remindersOnlyChanged) {
      final events = ref.watch(calendarEventsProvider).valueOrNull;
      if (events != null) {
        final slots = <DateTime, List<DateTime>>{};
        for (final event in events) {
          if (event.planId != plan.id ||
              !event.scheduledDateTime.isAfter(_rules().now) ||
              event.status == ReviewSessionStatus.completed ||
              event.status == ReviewSessionStatus.cancelled) {
            continue;
          }
          final at = event.scheduledDateTime.toLocal();
          slots
              .putIfAbsent(DateTime(at.year, at.month, at.day), () => [])
              .add(at);
        }
        preview = StudySchedulePreview(slotsByDay: slots);
      }
    }
    final recommendationKey = (_currentStep == 2 || (_currentStep > 2 && _periodDraft != null))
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
      _StudyPlanStep.frequency => StudyReminderFrequency(
        plan: plan,
        preview: preview,
        notifier: notifier,
        adjustSchedule: () => _goToStep(_StudyPlanStep.period),
        contentSettings: () => _goToStep(_StudyPlanStep.content),
        formatDate: (date) => '${date.day} ${_getMonth(date.month)}',
      ),
      _StudyPlanStep.content => _buildStep6Configuration(plan, notifier),
      _StudyPlanStep.review => _buildStep7Review(plan, preview),
    };

    final isLastStep = step == _StudyPlanStep.review;
    final isMaterialStep = step == _StudyPlanStep.material;
    final usesSageLayout =
        isMaterialStep || step == _StudyPlanStep.period || step == _StudyPlanStep.window || step == _StudyPlanStep.frequency;
    final palette = AppColors.of(context);
    final scheduleError = isLastStep && notifier.remindersOnlyChanged
        ? null
        : _stepScheduleError(plan, step, preview);
    final capacityShortfall =
        _currentStep >= 4 && plan.capacityError(preview.sessionCount) != null;
    final checkingSubmission = isLastStep && notifier.creationUnconfirmed;
    final canProceed = !_isProcessing && (checkingSubmission ||
        (scheduleError == null &&
        _hasStepInputs(plan, step) &&
        !(isLastStep && _saveNeedsAdjustment)));

    final scaffold = AppScaffold(
      backgroundColor: usesSageLayout && !palette.isDark
          ? const Color(0xFFF1F5E7)
          : isLastStep
          ? palette.secondaryLight
          : palette.background,
      appBar: AppTransparentAppBar(
        title: 'Create Study Plan',
        titleTextStyle: AppTypography.of(context).titleLarge!.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
        ),
        iconColor: palette.textPrimary,
        fallbackRouteName: RouteNames.study,
        onBackPressed: () => _prevStep(step),
      ),
      bottomNavigationBar: _buildWizardFooter(
        label: isLastStep
            ? (widget.editPlanId == null ? 'Create Study Plan' : 'Save Changes')
            : 'Continue',
        advance: !isLastStep,
        loading: _isProcessing && !isMaterialStep && !isLastStep,
        onPressed: canProceed
            ? (isLastStep ? _handleSavePlan : () => _nextStep(step))
            : null,
      ),
      body: Column(
        children: [
          _buildWizardProgress(),
          if (isLastStep && _saveError != null && !_isProcessing)
            _buildSaveFeedback(canProceed),
          Expanded(
            child: SingleChildScrollView(
              padding: isLastStep
                  ? const EdgeInsets.fromLTRB(16, 16, 16, 12)
                  : usesSageLayout
                  ? const EdgeInsets.fromLTRB(_wizardMargin, 28, _wizardMargin, 24)
                  : const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _contentWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      content,
                      if (_currentStep == 5 && plan.requiredLearningSlots > 0)
                        _buildCapacityFeedback(plan, preview),
                      if (scheduleError != null &&
                          scheduleError != _saveError &&
                          _currentStep != 4 &&
                          !(capacityShortfall &&
                              scheduleError ==
                                  plan.capacityError(preview.sessionCount)) &&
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
                      if (isLastStep) ...[
                        const SizedBox(height: 16),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            'Study reminders',
                            style: AppTypography.of(context).titleSmall,
                          ),
                          activeThumbColor: Colors.white,
                          activeTrackColor: AppColors.of(context).primaryAccent,
                          value: plan.notificationsEnabled,
                          onChanged: _isProcessing
                              ? null
                              : notifier.setNotificationsEnabled,
                        ),
                      ],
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
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: _isProcessing && isLastStep,
            child: scaffold,
          ),
          if (_isProcessing && isLastStep) ...[
            const ModalBarrier(dismissible: false, color: Colors.black54),
            Center(child: _buildCreationDialog()),
          ],
        ],
      ),
    );
  }

  Widget _buildCreationDialog() => Semantics(
    liveRegion: true,
    child: Material(
      color: Colors.white,
      elevation: 12,
      borderRadius: BorderRadius.circular(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: 156,
          maxWidth: 156,
          minHeight: 145,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: 44,
                child: CircularProgressIndicator(
                  color: AppColors.primaryDark,
                  backgroundColor: AppColors.primaryLight,
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                widget.editPlanId == null ? 'Creating plan…' : 'Saving plan…',
                textAlign: TextAlign.center,
                style: AppTypography.of(context).bodyMedium?.copyWith(
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  bool get _saveNeedsAdjustment =>
      _saveError != null &&
      RegExp(
        r'distinct|essential learning|learning items to cover|learning slots|per reminder',
        caseSensitive: false,
      ).hasMatch(_saveError!);

  Widget _buildSaveFeedback(bool canRetry) {
    final message = _saveError!;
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
                  if (_saveNeedsAdjustment)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => _goToStep(_StudyPlanStep.content),
                        child: const Text('Adjust Content Settings'),
                      ),
                    )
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

  Widget _buildWizardProgress() {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(_wizardMargin, 7, _wizardMargin, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _contentWidth),
          child: Semantics(
            label: 'Step ${_currentStep + 1} of ${_StudyPlanStep.values.length}',
            child: Row(
              children: [
                for (final step in _StudyPlanStep.values) ...[
                  if (step.index > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: step.index <= _currentStep
                            ? colors.foreground(AppColors.studyWizardPrimary)
                            : colors.outline(const Color(0xFFCDD5BA)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWizardFooter({
    required String label,
    required bool advance,
    required bool loading,
    required VoidCallback? onPressed,
  }) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.outline(const Color(0xFFD1D7C4)))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(_wizardMargin, 15, _wizardMargin, 16),
          child: Align(
            alignment: Alignment.center,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _contentWidth),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('study-wizard-action'),
                  onPressed: onPressed,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.studyWizardPrimary,
                    disabledBackgroundColor: colors.isDark
                        ? colors.border
                        : const Color(0xFFA1AE89),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: AppTypography.of(context).titleMedium!.copyWith(fontWeight: FontWeight.w800),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(child: Text(label, textAlign: TextAlign.center)),
                      if (advance) ...[
                        const SizedBox(width: 8),
                        if (loading)
                          const SizedBox.square(
                            dimension: 17,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        else
                          const Icon(Icons.arrow_forward_rounded),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMaterialProcessing() {
    final file = _pendingUpload;
    final progress = _extractingMaterial ? null : _uploadPercent;
    return Semantics(
      liveRegion: true,
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (file != null) ...[
              Text(file.name, style: AppTypography.of(context).titleMedium),
              const SizedBox(height: 8),
            ],
            Text(
              _extractingMaterial
                  ? 'Preparing document…'
                  : progress == null
                  ? 'Uploading document…'
                  : 'Uploading document… $progress%',
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: progress == null ? null : progress / 100),
          ],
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
          'Step ${_currentStep + 1} of ${_StudyPlanStep.values.length}',
          style: AppTypography.of(
            context,
          ).labelMedium!.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: AppColors.of(context).foreground(AppColors.studyWizardPrimary),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Add study material',
          style: AppTypography.of(
            context,
          ).titleLarge!.copyWith(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text('Choose a document to get started.', style: AppTypography.of(context).bodyLarge),
        const SizedBox(height: 22),
        if (_sourceError case final message?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppErrorView(
              title: 'Couldn’t open study material',
              message: _pendingUpload == null
                  ? message
                  : '${_pendingUpload!.name}\n$message',
              retryLabel: 'Retry',
              onRetry: () => _loadSource(file: _pendingUpload),
            ),
          ),
        if (_isProcessing)
          _buildMaterialProcessing()
        else if (plan.documentId != null && plan.documentId!.isNotEmpty)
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
                              ScaffoldMessenger.of(context).showFeedback(
                                'Document removed',
                                tone: FeedbackTone.success,
                                duration: Duration(seconds: 2),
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
          StudyMaterialUploadCard(
            onBrowse: widget.editPlanId == null ? _pickFile : null,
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
                      LearningCategoryIcon(mode.category, size: 44),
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
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final olive = colors.foreground(AppColors.studyWizardPrimary);
    final outline = colors.outline(const Color(0xFFD6D9CE));
    final title = type.titleLarge!.copyWith(fontSize: 18, fontWeight: FontWeight.w800);
    final rules = _rules();
    final start = plan.effectiveStartDate;
    final end = plan.effectiveEndDate;
    final calendarDays = start == null || end == null ? 0 : plan.totalDays;
    final studyDays = calendarDays == 0 ? 0 : plan.selectedStudyDays;
    final baseStart = start != null && rules.allowsDate(start) ? start : rules.today;
    final eligible = plan.applicableWeekdays;
    final suggestion = recommendationState?.valueOrNull;
    const presets = [(1, '1 Day'), (7, '1 Week'), (14, '2 Weeks'), (30, '1 Month')];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Step 3 of 7', style: type.labelLarge!.copyWith(color: olive, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Study period', style: type.titleLarge!.copyWith(fontSize: 27, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        StudyRecommendationCard(
          recommendation: suggestion,
          loading: recommendationState?.isLoading ?? false,
          applied: suggestion?.schedule?.matches(plan) ?? false,
          onApply: () {
            if (suggestion != null && !notifier.applyRecommendation(suggestion)) {
              if (recommendationKey != null) _refreshRecommendation(recommendationKey);
              _showError('That recommendation is no longer available. Choose dates manually or apply the refreshed suggestion.');
            }
          },
        ),
        const SizedBox(height: 22),
        Text('Duration', style: title),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: outline),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Row(
              children: [
                for (final (index, (days, label)) in presets.indexed) ...[
                  if (index > 0)
                    SizedBox(
                      width: 1,
                      height: 26,
                      child: ColoredBox(
                        color: calendarDays != days && calendarDays != presets[index - 1].$1
                            ? outline
                            : Colors.transparent,
                      ),
                    ),
                  Expanded(
                    child: _periodChoice(
                      label: label,
                      selected: calendarDays == days,
                      filled: true,
                      onTap: rules.allowsDate(StudyScheduleRules.endForDuration(baseStart, days))
                          ? () => notifier.setDateRange(baseStart, StudyScheduleRules.endForDuration(baseStart, days))
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _periodDateTile('Start date', start, () => _pickPeriodDate(plan, notifier, startField: true))),
              const SizedBox(width: 10),
              Expanded(child: _periodDateTile('End date', end, () => _pickPeriodDate(plan, notifier, startField: false))),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(child: Text('Study days', style: title)),
            TextButton(
              onPressed: eligible.isEmpty || eligible.every(plan.weekdays.contains)
                  ? null
                  : notifier.selectAllStudyDays,
              child: Text('Select all', style: type.labelLarge!.copyWith(color: olive, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var index = 0; index < _dayNames.length; index++) ...[
              if (index > 0) const SizedBox(width: 5),
              Expanded(
                child: _periodChoice(
                  label: _dayNames[index],
                  selected: eligible.contains(index + 1) && plan.weekdays.contains(index + 1),
                  onTap: eligible.contains(index + 1)
                      ? () => notifier.toggleWeekday(index + 1)
                      : null,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: outline),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text.rich(
            TextSpan(
              style: type.bodyMedium!.copyWith(color: colors.textPrimary),
              children: [
                TextSpan(
                  text: '$studyDays ${studyDays == 1 ? 'study day' : 'study days'}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                TextSpan(
                  text: '  ·  $calendarDays ${calendarDays == 1 ? 'calendar day' : 'calendar days'}',
                  style: TextStyle(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _periodChoice({
    required String label,
    required bool selected,
    required VoidCallback? onTap,
    bool filled = false,
  }) {
    final colors = AppColors.of(context);
    const olive = AppColors.studyWizardPrimary;
    final accent = colors.foreground(olive);
    final background = selected
        ? (filled ? olive : colors.primaryLight)
        : (filled ? Colors.transparent : colors.surface);
    final foreground = onTap == null
        ? colors.textSecondary.withValues(alpha: 0.55)
        : selected ? (filled ? Colors.white : accent) : colors.textPrimary;
    final radius = BorderRadius.circular(8);
    return Semantics(
      key: ValueKey('study-period-$label'),
      button: true,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: filled ? BorderSide.none : BorderSide(
            color: selected ? accent : colors.outline(const Color(0xFFD6D9CE)),
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, style: AppTypography.of(context).labelLarge!.copyWith(
                    fontWeight: FontWeight.w700,
                    color: foreground,
                  )),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _periodDateTile(String label, DateTime? date, VoidCallback onTap) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final radius = BorderRadius.circular(9);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.outline(const Color(0xFFD6D9CE))),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, style: type.bodySmall!.copyWith(color: colors.textSecondary)),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        date == null ? 'Choose date' : '${date.day} ${_getMonth(date.month)} ${date.year}',
                        style: type.titleLarge!.copyWith(fontSize: 19, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Icon(Icons.calendar_month_outlined, size: 22, color: colors.foreground(AppColors.studyWizardPrimary)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickPeriodDate(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier, {
    required bool startField,
  }) async {
    final rules = _rules();
    final previousStart = plan.effectiveStartDate;
    final previousEnd = plan.effectiveEndDate;
    final start = previousStart != null && rules.allowsDate(previousStart) ? previousStart : null;
    final first = startField ? rules.today : start ?? rules.today;
    final horizon = StudyScheduleRules.day(rules.today, 365);
    final periodLimit = StudyScheduleRules.endForDuration(first, 90);
    final last = startField || horizon.isBefore(periodLimit) ? horizon : periodLimit;
    final current = (startField ? previousStart : previousEnd) ?? first;
    final initial = current.isBefore(first) ? first : current.isAfter(last) ? last : current;

    final picked = await showDatePicker(
      context: context,
      currentDate: rules.today,
      firstDate: first,
      lastDate: last,
      initialDate: initial,
      helpText: startField ? 'Select start date' : 'Select end date',
    );
    if (!mounted || picked == null || _step != _StudyPlanStep.period) return;
    if (!_rules().allowsDate(picked)) {
      _showError('Choose a current or future study date.');
      return;
    }
    if (startField) {
      final end = previousEnd != null && !previousEnd.isBefore(picked) &&
              !previousEnd.isAfter(StudyScheduleRules.endForDuration(picked, 90))
          ? previousEnd
          : null;
      notifier.setDateRange(picked, end);
    } else {
      notifier.setDateRange(start, picked);
    }
  }

  Widget _buildStep4TimeWindow(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final olive = colors.foreground(AppColors.studyWizardPrimary);
    final start = TimeOfDay(hour: plan.activeStartHour, minute: plan.activeStartMinute);
    final end = TimeOfDay(hour: plan.activeEndHour, minute: plan.activeEndMinute);
    final remaining = _rules().remainingTodayMinutes(plan);
    final duration = plan.activeWindowMinutes;
    final hint = switch (remaining) {
      0 when duration > 0 && plan.totalDays > 1 =>
        'No time remains in today’s window. Reminders can still start on a later selected day.',
      final int minutes when minutes > 0 && minutes < duration =>
        'The start time has passed. Reminders will use the remaining window today (${StudyPlanModel.durationLabel(minutes)}).',
      _ => 'Reminders are scheduled only in this window.',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Step 4 of 7', style: type.labelLarge!.copyWith(color: olive, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Study time', style: type.titleLarge!.copyWith(fontSize: 27, fontWeight: FontWeight.w800)),
        const SizedBox(height: 3),
        Text('Choose your reminder hours.', style: type.bodyMedium!.copyWith(color: colors.textSecondary)),
        const SizedBox(height: 26),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildTimePickerBox(
                  label: 'Start time',
                  time: start,
                  onTap: () => _pickStudyTime(plan, notifier, start, isStart: true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTimePickerBox(
                  label: 'End time',
                  time: end,
                  onTap: () => _pickStudyTime(plan, notifier, end, isStart: false),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 23),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.schedule_rounded, color: olive, size: 23),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Daily study window', style: type.labelLarge!.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      duration > 0 ? plan.windowDurationLabel : '—',
                      textAlign: TextAlign.end,
                      style: type.titleMedium!.copyWith(color: olive, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildStudyTimeline(start.hour * 60 + start.minute, end.hour * 60 + end.minute),
            ],
          ),
        ),
        const SizedBox(height: 15),
        Text(hint, style: type.bodyMedium!.copyWith(color: colors.textSecondary)),
      ],
    );
  }

  Widget _buildTimePickerBox({
    required String label,
    required TimeOfDay time,
    required VoidCallback onTap,
  }) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final radius = BorderRadius.circular(10);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.outline(const Color(0xFFBFC8B7))),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, style: type.bodySmall!.copyWith(color: colors.textSecondary)),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        MaterialLocalizations.of(context).formatTimeOfDay(time),
                        style: type.titleLarge!.copyWith(fontSize: 21, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.schedule_rounded, color: colors.foreground(AppColors.studyWizardPrimary), size: 23),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudyTimeline(int start, int end) {
    final colors = AppColors.of(context);
    const labels = ['12 AM', '6 AM', '12 PM', '6 PM', '12 AM'];
    const minutesInDay = 24 * 60;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final labelWidth = width / labels.length;
          final trackWidth = width - labelWidth;
          final trackLeft = labelWidth / 2;
          return SizedBox(
            height: 44,
            child: Stack(
              children: [
                Positioned(
                  left: trackLeft,
                  width: trackWidth,
                  top: 0,
                  height: 11,
                  child: DecoratedBox(
                    key: const ValueKey('study-time-timeline-track'),
                    decoration: BoxDecoration(
                      color: colors.tintedSurface(const Color(0xFFE6EDD6)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                if (end > start)
                  Positioned(
                    left: trackLeft + trackWidth * start / minutesInDay,
                    width: trackWidth * (end - start) / minutesInDay,
                    top: 0,
                    height: 11,
                    child: DecoratedBox(
                      key: const ValueKey('study-time-timeline-window'),
                      decoration: BoxDecoration(
                        color: colors.foreground(AppColors.studyWizardPrimary),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                for (var index = 0; index < labels.length; index++)
                  Positioned(
                    left: trackWidth * index / (labels.length - 1),
                    width: labelWidth,
                    top: 15,
                    bottom: 0,
                    child: Column(
                      children: [
                        Container(width: 1, height: 6, color: colors.textSecondary),
                        const SizedBox(height: 3),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(labels[index], style: AppTypography.of(context).labelSmall!.copyWith(color: colors.textSecondary)),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickStudyTime(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
    TimeOfDay initial, {
    required bool isStart,
  }) async {
    final time = await showModalBottomSheet<TimeOfDay>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: false,
      barrierColor: Colors.black38,
      backgroundColor: AppColors.of(context).surface,
      clipBehavior: Clip.antiAlias,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => StudyTimePicker(plan: plan, isStart: isStart, initialTime: initial),
    );
    if (!mounted || time == null) return;
    final current = ref.read(studyPlanSetupNotifierProvider(widget.documentId));
    final error = _rules().timeSelectionError(current, time.hour * 60 + time.minute, isStart: isStart);
    if (error != null) {
      _showError(error);
      return;
    }
    notifier.setActiveHours(
      startHour: isStart ? time.hour : current.activeStartHour,
      startMinute: isStart ? time.minute : current.activeStartMinute,
      endHour: isStart ? current.activeEndHour : time.hour,
      endMinute: isStart ? current.activeEndMinute : time.minute,
    );
  }

  Widget _buildStep6Configuration(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    final quizCounts = _contentQuantities(
      plan,
      [1, 2, 3, 5, 10, 20, 50],
      plan.quizQuestionCount,
      50,
    );
    final keyPointCounts = _contentQuantities(
      plan,
      [5, 10, 15, 20],
      plan.keyPointCount,
      20,
    );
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
              if (widget.editPlanId == null)
                const Text('One question per reminder · Three answer options')
              else if (plan.quizQuestionCount == 1 &&
                  plan.quizQuestionType == 'Single-Answer Multiple Choice')
                const Text('One multiple-choice question per reminder')
              else
              _buildDropdown(
                label: 'Questions per reminder',
                options: quizCounts.map((count) => '$count ${count == 1 ? 'question' : 'questions'}').toList(),
                value: '${plan.quizQuestionCount} ${plan.quizQuestionCount == 1 ? 'question' : 'questions'}',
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
                subtitle: const Text(
                  'Override adaptive difficulty for this plan.',
                ),
                value: plan.difficultyLocked,
                onChanged: notifier.setDifficultyLocked,
              ),
              const SizedBox(height: AppSpacing.md),
              if (widget.editPlanId != null &&
                  (plan.quizQuestionCount != 1 ||
                      plan.quizQuestionType != 'Single-Answer Multiple Choice'))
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
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: AppTypography.of(
                context,
              ).titleSmall!.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.md),
            ...children,
          ],
        ),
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

  List<int> _contentQuantities(
    StudyPlanModel plan,
    List<int> presets,
    int selected,
    int maximum,
  ) {
    final limit = (plan.estimatedDistinctItems ?? maximum).clamp(1, maximum);
    final reminders = _rules().preview(plan, checkQuantity: false).sessionCount;
    final minimum = reminders == 0
        ? 1
        : (plan.requiredLearningSlots + reminders - 1) ~/ reminders;
    return {
      1,
      2,
      ...presets,
      minimum.clamp(1, limit),
      limit,
      selected,
    }.where((count) => count <= limit || count == selected).toList()..sort();
  }

  Widget _buildFlashcardCountSelector(
    StudyPlanModel plan,
    StudyPlanSetupNotifier notifier,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Flashcards per reminder',
          style: AppTypography.of(
            context,
          ).titleSmall!.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Cards may be revisited across reminders.',
          style: AppTypography.of(
            context,
          ).bodySmall!.copyWith(color: AppColors.of(context).textSecondary),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children:
              _contentQuantities(
                plan,
                [10, 20, 30, 50],
                plan.flashcardCount,
                50,
              ).map((count) {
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
              }).toList(),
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
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Expanded(
                child: Text(
                  'Review your plan',
                  style: type.headlineMedium?.copyWith(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.38,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primaryLight,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    child: Text(
                      'Step 7 of 7',
                      textAlign: TextAlign.center,
                      style: type.labelSmall?.copyWith(
                        color: colors.primaryDarkAccent,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        StudyScheduleReview(
          plan: plan,
          preview: preview,
          showCapacityWarning: !ref
              .read(studyPlanSetupNotifierProvider(widget.documentId).notifier)
              .remindersOnlyChanged,
          onEdit: _isProcessing
              ? null
              : (index) => _goToStep(_StudyPlanStep.values[index]),
        ),
      ],
    );
  }

  Widget _buildCapacityFeedback(
    StudyPlanModel plan,
    StudySchedulePreview preview, {
    bool inline = false,
  }) {
    final available = preview.sessionCount * plan.itemsPerSession;
    final required = plan.requiredLearningSlots;
    final issue = plan.capacityError(preview.sessionCount);
    final insufficient = issue != null;
    final colors = AppColors.of(context);
    final accent = insufficient ? colors.warning : colors.success;
    final preferences = ref.watch(studyCapacityPreferencesProvider).valueOrNull;
    final delivery = preferences == null
        ? null
        : preview.deliveryUpperBound(
            enabled:
                plan.notificationsEnabled && preferences['enabled'] == true,
            dailyLimit: preferences['daily_limit'] as int?,
            quietStart: preferences['quiet_enabled'] == true
                ? preferences['quiet_start'] as int?
                : null,
            quietEnd: preferences['quiet_enabled'] == true
                ? preferences['quiet_end'] as int?
                : null,
          );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${preview.sessionCount} reminders x ${plan.itemsPerSession} items = $available review opportunities',
          style: AppTypography.of(context).bodyMedium,
        ),
        Text(
          '$required estimated items needed for source coverage',
          style: AppTypography.of(context).bodySmall,
        ),
        if (plan.estimatedDistinctItems case final limit?)
          Text(
            'About $limit distinct items supported per reminder',
            style: AppTypography.of(context).bodySmall,
          ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          delivery == null
              ? 'Account settings may affect notification delivery.'
              : 'Up to $delivery of ${preview.sessionCount} reminders fit current account settings.',
          style: AppTypography.of(context).bodySmall,
        ),
      ],
    );
    if (inline) return details;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (insufficient && _currentStep != 4) ...[
            Text(
              issue,
              style: AppTypography.of(
                context,
              ).bodyMedium?.copyWith(color: accent),
            ),
            if ((plan.estimatedDistinctItems ?? 999) >= plan.itemsPerSession)
              TextButton(
                onPressed: () => _goToStep(_StudyPlanStep.frequency),
                child: const Text('Adjust Schedule'),
              ),
          ],
          ExpansionTile(
            initiallyExpanded: false,
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(
              'Learning coverage details',
              style: AppTypography.of(
                context,
              ).titleSmall?.copyWith(color: accent),
            ),
            children: [details],
          ),
        ],
      ),
    );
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
