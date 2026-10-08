import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../app/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../documents/domain/models/document_model.dart';
import '../../../documents/presentation/providers/documents_provider.dart';
import '../../domain/models/study_plan_model.dart';
import '../providers/study_plan_provider.dart';

class StudyPlanSetupScreen extends ConsumerWidget {
  final String documentId;

  const StudyPlanSetupScreen({super.key, required this.documentId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final docAsync = ref.watch(documentDetailsProvider(documentId));

    return docAsync.when(
      loading: () => const AppScaffold(
        body: Center(child: AppLoading(message: 'Loading study plan setup...')),
      ),
      error: (err, _) => AppScaffold(
        appBar: AppBar(title: const Text('Study Plan')),
        body: Center(child: Text('Error: $err')),
      ),
      data: (doc) {
        final document =
            doc ??
            DocumentModel(
              id: documentId,
              title: 'Machine Learning Foundations.pdf',
              type: DocumentType.pdf,
              sizeBytes: 2450000,
              createdAt: DateTime.now(),
              pageCount: 12,
            );

        final plan = ref.watch(
          studyPlanSetupNotifierProvider((document.id, document.title)),
        );
        final notifier = ref.read(
          studyPlanSetupNotifierProvider((
            document.id,
            document.title,
          )).notifier,
        );
        final validationError = plan.validationErrorMessage;

        return AppScaffold(
          appBar: AppBar(title: const Text('Study Plan Setup')),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: AppButton(
              label: 'Save & View Revision Calendar',
              icon: Icons.calendar_today_rounded,
              onPressed: plan.isScheduleValid
                  ? () async {
                      final success = await notifier.savePlan();
                      if (success && context.mounted) {
                        context.pushNamed(RouteNames.revisionCalendar);
                      }
                    }
                  : null,
            ),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Document Header Card
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: document.type.backgroundColor,
                              borderRadius: AppSpacing.roundedSm,
                            ),
                            child: Icon(
                              document.type.icon,
                              color: document.type.color,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  document.title,
                                  style: AppTypography.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Configuring adaptive spaced repetition schedule',
                                  style: AppTypography.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Learning Mode
                    Text(
                      'Preferred Learning Mode',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Choose how you want to be quizzed during review notifications.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: LearningMode.values.map((mode) {
                        final isSelected = plan.learningMode == mode;
                        return ChoiceChip(
                          avatar: Icon(
                            mode.icon,
                            size: 16,
                            color: isSelected
                                ? Colors.white
                                : AppColors.primary,
                          ),
                          label: Text(mode.label),
                          selected: isSelected,
                          onSelected: (_) => notifier.setLearningMode(mode),
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Daily Reminder Count
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Daily Study Reminders',
                          style: AppTypography.titleSmall.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: AppSpacing.roundedSm,
                          ),
                          child: Text(
                            '${plan.dailyReminderCount} sessions / day',
                            style: AppTypography.labelLarge.copyWith(
                              color: AppColors.primaryDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Slider(
                      value: plan.dailyReminderCount.toDouble(),
                      min: 1,
                      max: 6,
                      divisions: 5,
                      label: '${plan.dailyReminderCount}',
                      onChanged: (val) =>
                          notifier.setDailyReminders(val.round()),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // Minimum Interval between reminders
                    Text(
                      'Minimum Spacing Interval',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Minimum required duration between two review sessions.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [60, 120, 180, 240].map((mins) {
                        final isSelected = plan.minIntervalMinutes == mins;
                        return ChoiceChip(
                          label: Text(
                            '${mins ~/ 60} Hour${mins >= 120 ? 's' : ''}',
                          ),
                          selected: isSelected,
                          onSelected: (_) =>
                              notifier.setMinIntervalMinutes(mins),
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.xl),

                    // Active Study Hours
                    Text(
                      'Active Study Window',
                      style: AppTypography.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Reminders are only scheduled during your active hours.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: _TimeBox(
                            label: 'Start Time',
                            timeString: _formatTime(
                              plan.activeStartHour,
                              plan.activeStartMinute,
                            ),
                            onTap: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay(
                                  hour: plan.activeStartHour,
                                  minute: plan.activeStartMinute,
                                ),
                              );
                              if (picked != null) {
                                notifier.setActiveHours(
                                  startHour: picked.hour,
                                  startMinute: picked.minute,
                                  endHour: plan.activeEndHour,
                                  endMinute: plan.activeEndMinute,
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _TimeBox(
                            label: 'End Time',
                            timeString: _formatTime(
                              plan.activeEndHour,
                              plan.activeEndMinute,
                            ),
                            onTap: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay(
                                  hour: plan.activeEndHour,
                                  minute: plan.activeEndMinute,
                                ),
                              );
                              if (picked != null) {
                                notifier.setActiveHours(
                                  startHour: plan.activeStartHour,
                                  startMinute: plan.activeStartMinute,
                                  endHour: picked.hour,
                                  endMinute: picked.minute,
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),

                    // Validation Error Banner if schedule is invalid
                    if (validationError != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: AppSpacing.roundedSm,
                          border: Border.all(
                            color: AppColors.error.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: AppColors.error,
                              size: 20,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                validationError,
                                style: AppTypography.bodySmall.copyWith(
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.xl),

                    // Schedule Duration (Ongoing toggle)
                    AppCard(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Ongoing Adaptive Plan'),
                            subtitle: const Text(
                              'Automatically schedule reviews until mastery is reached.',
                            ),
                            value: plan.isOngoing,
                            onChanged: (val) {
                              notifier.setDateRange(
                                start: plan.startDate,
                                end: val
                                    ? null
                                    : DateTime.now().add(
                                        const Duration(days: 30),
                                      ),
                                isOngoing: val,
                              );
                            },
                          ),
                          const Divider(),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Push Notifications'),
                            subtitle: const Text(
                              'Receive study prompt reminders on your device.',
                            ),
                            value: plan.notificationsEnabled,
                            onChanged: (val) =>
                                notifier.setNotificationsEnabled(val),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Note: System notification scheduling is simulated in this phase until native platform background alarms are connected.',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.textTertiary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }
}

class _TimeBox extends StatelessWidget {
  final String label;
  final String timeString;
  final VoidCallback onTap;

  const _TimeBox({
    required this.label,
    required this.timeString,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.roundedSm,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: AppSpacing.roundedSm,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTypography.bodySmall.copyWith(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  timeString,
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Icon(
                  Icons.access_time_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
