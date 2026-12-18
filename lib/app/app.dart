import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_constants.dart';
import '../features/study_plan/presentation/widgets/study_reminder_coordinator.dart';
import '../features/tasks/presentation/widgets/task_reminder_coordinator.dart';
import '../shared/providers/theme_provider.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class RecallAiApp extends ConsumerWidget {
  const RecallAiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) => StudyReminderCoordinator(
        router: router,
        child: TaskReminderCoordinator(
          router: router,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
