import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../core/widgets/app_back_button.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../domain/models/notification_preference_model.dart';
import '../providers/smart_recall_provider.dart';

class SmartRecallSetupScreen extends ConsumerStatefulWidget {
  final String? initialSubjectId;
  final String? initialDocumentId;

  const SmartRecallSetupScreen({
    super.key,
    this.initialSubjectId,
    this.initialDocumentId,
  });

  @override
  ConsumerState<SmartRecallSetupScreen> createState() =>
      _SmartRecallSetupScreenState();
}

class _SmartRecallSetupScreenState
    extends ConsumerState<SmartRecallSetupScreen> {
  late int _dailyCount;
  late int _minIntervalMinutes;
  late int _startHour;
  late int _endHour;
  late RecallLearningMode _learningMode;
  late bool _adaptiveRevision;
  late bool _quietHours;
  String? _focusedSubjectId;

  bool _initialized = false;

  @override
  Widget build(BuildContext context) {
    final prefsAsync = ref.watch(smartRecallPreferencesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Smart Recall Setup'),
        leading: const AppBackButton(fallbackRouteName: RouteNames.recall),
      ),
      body: prefsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (prefs) {
          if (!_initialized) {
            _dailyCount = prefs.dailyNotificationCount;
            _minIntervalMinutes = prefs.minIntervalMinutes;
            _startHour = prefs.activeHoursStartHour;
            _endHour = prefs.activeHoursEndHour;
            _learningMode = prefs.learningMode;
            _adaptiveRevision = prefs.adaptiveRevisionEnabled;
            _quietHours = prefs.quietHoursEnabled;
            _focusedSubjectId =
                widget.initialSubjectId ?? prefs.focusedSubjectId;
            _initialized = true;
          }

          final currentDraft = NotificationPreferenceModel(
            dailyNotificationCount: _dailyCount,
            minIntervalMinutes: _minIntervalMinutes,
            activeHoursStartHour: _startHour,
            activeHoursEndHour: _endHour,
            learningMode: _learningMode,
            adaptiveRevisionEnabled: _adaptiveRevision,
            quietHoursEnabled: _quietHours,
            focusedSubjectId: _focusedSubjectId,
          );

          final isValid = currentDraft.isValidSchedule;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              // 1. Learning Mode Selection
              Text('Learning Mode', style: AppTypography.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: RecallLearningMode.values.map((mode) {
                  final isSelected = _learningMode == mode;
                  return ChoiceChip(
                    label: Text(mode.label),
                    selected: isSelected,
                    selectedColor: AppColors.primaryLight,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                    onSelected: (val) {
                      if (val) setState(() => _learningMode = mode);
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: AppSpacing.lg),

              // 2. Daily Notification Budget
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Daily Reminders', style: AppTypography.titleSmall),
                  Text(
                    '$_dailyCount / day',
                    style: AppTypography.titleMedium.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _dailyCount.toDouble(),
                min: 1,
                max: 10,
                divisions: 9,
                label: '$_dailyCount',
                activeColor: AppColors.primary,
                onChanged: (val) {
                  setState(() => _dailyCount = val.toInt());
                },
              ),

              const SizedBox(height: AppSpacing.md),

              // 3. Minimum Interval Between Reminders
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Minimum Interval', style: AppTypography.titleSmall),
                  Text(
                    '$_minIntervalMinutes min',
                    style: AppTypography.titleMedium.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              Slider(
                value: _minIntervalMinutes.toDouble(),
                min: 30,
                max: 180,
                divisions: 5,
                label: '$_minIntervalMinutes min',
                activeColor: AppColors.primary,
                onChanged: (val) {
                  setState(() => _minIntervalMinutes = val.toInt());
                },
              ),

              const SizedBox(height: AppSpacing.md),

              // 4. Active Hours Window
              Text('Active Study Hours', style: AppTypography.titleSmall),
              const SizedBox(height: 4),
              Text(
                'Reminders are only delivered between $_startHour:00 and $_endHour:00',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              RangeSlider(
                values: RangeValues(_startHour.toDouble(), _endHour.toDouble()),
                min: 6,
                max: 24,
                divisions: 18,
                labels: RangeLabels('$_startHour:00', '$_endHour:00'),
                activeColor: AppColors.primary,
                onChanged: (values) {
                  setState(() {
                    _startHour = values.start.toInt();
                    _endHour = values.end.toInt();
                  });
                },
              ),

              // Validation Message
              if (!isValid) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    borderRadius: AppSpacing.roundedSm,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.error,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Schedule exceeds active hours. Reduce daily count or minimum interval.',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: AppSpacing.lg),

              // 5. Adaptive Spaced Repetition Toggle
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Adaptive Spaced Repetition (SM-2)'),
                subtitle: const Text(
                  'Automatically increases interval for mastered concepts and schedules weak ones sooner.',
                ),
                value: _adaptiveRevision,
                activeThumbColor: AppColors.primary,
                onChanged: (val) {
                  setState(() => _adaptiveRevision = val);
                },
              ),

              // 6. Quiet Hours Toggle
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Quiet Hours Protection'),
                subtitle: const Text(
                  'Blocks notifications outside active study hours.',
                ),
                value: _quietHours,
                activeThumbColor: AppColors.primary,
                onChanged: (val) {
                  setState(() => _quietHours = val);
                },
              ),

              const SizedBox(height: AppSpacing.xl),

              // Save Button
              ElevatedButton(
                onPressed: isValid
                    ? () async {
                        await ref
                            .read(smartRecallPreferencesProvider.notifier)
                            .updatePreferences(currentDraft);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Smart Recall preferences saved!'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                          context.pop();
                        }
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: AppSpacing.roundedMd,
                  ),
                ),
                child: const Text('Save Configuration'),
              ),
            ],
          );
        },
      ),
    );
  }
}
