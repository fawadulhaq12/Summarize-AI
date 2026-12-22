import '../../../../core/widgets/learning_category_icon.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loading.dart';
import '../../../../core/widgets/app_scaffold.dart';
import '../../../../core/widgets/app_transparent_app_bar.dart';
import '../../../study_plan/presentation/providers/study_progress_provider.dart';
import '../../../study_plan/presentation/providers/study_schedule_clock.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen>
    with WidgetsBindingObserver {
  DateTime? _selectedDate;
  Timer? _refreshTimer;

  static DateTime _day(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _selectedDate == null) {
        ref.invalidate(studyProgressProvider(_day(DateTime.now())));
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(
        studyProgressProvider(_selectedDate ?? _day(DateTime.now())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final today =
        ref.watch(
          studyScheduleTickProvider.select(
            (value) => value.valueOrNull == null ? null : _day(value.value!),
          ),
        ) ??
        _day(DateTime.now());
    final date = _selectedDate ?? today;
    final progress = ref.watch(studyProgressProvider(date));
    final text = Theme.of(context).textTheme;
    return AppScaffold(
      appBar: const AppTransparentAppBar(
        title: 'Learning Analytics',
        fallbackRouteName: RouteNames.home,
      ),
      body: progress.when(
        loading: () => const AppLoading(message: 'Loading study progress...'),
        error: (_, _) => AppErrorView(
          title: 'Couldn’t load progress',
          message: 'Check your connection and try again.',
          onRetry: () => ref.invalidate(studyProgressProvider(date)),
        ),
        data: (value) {
          final daily = (value['daily'] as Map?) ?? {};
          final weak = (value['weak_topics'] as List?) ?? [];
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(studyProgressProvider(date));
              await ref.read(studyProgressProvider(date).future);
            },
            child: ListView(
              padding: AppSpacing.paddingLg,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Daily Study Progress',
                        style: text.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Choose date',
                      icon: const Icon(Icons.calendar_today_outlined),
                      onPressed: () async {
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: date,
                          firstDate: DateTime(2000),
                          lastDate: today,
                        );
                        if (selected != null && mounted) {
                          setState(
                            () => _selectedDate = selected == today
                                ? null
                                : selected,
                          );
                        }
                      },
                    ),
                  ],
                ),
                Text(
                  MaterialLocalizations.of(context).formatFullDate(date),
                  style: text.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${daily['completion_percentage'] ?? 0}% completed',
                        style: text.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      LinearProgressIndicator(
                        value:
                            ((daily['completion_percentage'] as num?) ?? 0) /
                            100,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _metrics(context, daily, const {
                        'scheduled': 'Scheduled',
                        'completed': 'Completed',
                        'remaining': 'Remaining',
                        'missed': 'Missed',
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Learning activity', style: text.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: _metrics(context, daily, const {
                    'quiz_accuracy': 'Quiz accuracy',
                    'correct': 'Correct answers',
                    'incorrect': 'Incorrect answers',
                    'flashcards': 'Flashcards reviewed',
                    'summaries': 'Summaries read',
                    'key_points': 'Key points reviewed',
                  }),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Weak Topics', style: text.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: weak.isEmpty
                      ? const Text(
                          'No weak topics have been identified from sufficient quiz evidence.',
                        )
                      : Column(
                          children: [
                            for (final item in weak)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(item['topic'] as String),
                                subtitle: Text(
                                  '${item['title']} · ${item['incorrect']} incorrect of ${item['attempts']} recent answers',
                                ),
                                trailing: item['session_id'] != null
                                    ? const Icon(Icons.chevron_right)
                                    : null,
                                onTap: item['session_id'] == null
                                    ? null
                                    : () => context.push(
                                        '/study-plans/${item['plan_id']}/sessions/${item['session_id']}',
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

  LearningCategory? _metricCategory(String metric) => switch (metric) {
    'quiz_accuracy' || 'correct' || 'incorrect' => LearningCategory.quiz,
    'flashcards' => LearningCategory.flashcards,
    'summaries' => LearningCategory.summary,
    'key_points' => LearningCategory.keyPoints,
    _ => null,
  };

  Widget _metrics(
    BuildContext context,
    Map daily,
    Map<String, String> labels,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - AppSpacing.md) / 2;
      return Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          for (final entry in labels.entries)
            SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.key == 'quiz_accuracy'
                        ? daily[entry.key] == null
                              ? '—'
                              : '${daily[entry.key]}%'
                        : '${daily[entry.key] ?? 0}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Row(children: [
                    if (_metricCategory(entry.key) case final category?) ...[
                      LearningCategoryIcon(category, size: 24),
                      const SizedBox(width: AppSpacing.xxs),
                    ],
                    Expanded(child: Text(entry.value, style: Theme.of(context).textTheme.bodySmall)),
                  ]),
                ],
              ),
            ),
        ],
      );
    },
  );
}
