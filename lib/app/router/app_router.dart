import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/analytics/presentation/screens/analytics_screen.dart';
import '../../features/authentication/presentation/providers/auth_provider.dart';
import '../../features/authentication/presentation/screens/login_screen.dart';
import '../../features/authentication/presentation/screens/reset_password_screen.dart';
import '../../features/authentication/presentation/screens/signup_screen.dart';
import '../../features/concepts/presentation/screens/key_concepts_screen.dart';
import '../../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../../features/documents/presentation/screens/document_details_screen.dart';
import '../../features/documents/presentation/screens/document_preview_screen.dart';
import '../../features/documents/presentation/screens/document_processing_screen.dart';
import '../../features/documents/domain/models/upload_file_info.dart';
import '../../features/documents/presentation/screens/documents_screen.dart';
import '../../features/documents/presentation/screens/upload_document_screen.dart';
import '../../features/navigation/presentation/screens/main_shell.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/onboarding/presentation/providers/onboarding_provider.dart';
import '../../features/onboarding/presentation/screens/onboarding_screen.dart';
import '../../features/onboarding/presentation/screens/splash_screen.dart';
import '../../features/plagiarism/presentation/screens/plagiarism_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../../features/profile/presentation/screens/profile_type_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import '../../features/study/presentation/screens/study_screen.dart';
import '../../features/action_items/presentation/screens/action_items_screen.dart';
import '../../features/summarizer/domain/models/summary_source.dart';
import '../../features/study_plan/presentation/screens/study_session_screen.dart';
import '../../features/study_plan/presentation/screens/study_quiz_sessions_screen.dart';
import '../../features/summarizer/presentation/screens/generated_summary_screen.dart';
import '../../features/summarizer/presentation/screens/summary_history_screen.dart';
import '../../features/summarizer/presentation/screens/summary_workspace_screen.dart';
import '../../features/tasks/presentation/screens/tasks_screen.dart';
import '../../features/smart_recall/presentation/screens/smart_recall_dashboard_screen.dart';
import '../../features/smart_recall/presentation/screens/smart_recall_setup_screen.dart';
import '../../features/flashcards/presentation/screens/flashcards_screen.dart';
import '../../features/quiz/presentation/screens/answer_explanation_screen.dart';
import '../../features/quiz/presentation/screens/mcq_generator_screen.dart';
import '../../features/quiz/presentation/screens/mcq_practice_screen.dart';
import '../../features/quiz/presentation/screens/practice_results_screen.dart';
import '../../features/study_plan/presentation/screens/revision_calendar_screen.dart';
import '../../features/study_plan/presentation/screens/study_plan_setup_screen.dart';
import '../../features/study_plan/presentation/screens/daily_study_goals_screen.dart';
import '../../features/curriculum/presentation/screens/subject_library_screen.dart';
import '../../features/curriculum/presentation/screens/chapter_explorer_screen.dart';
import '../../features/curriculum/presentation/screens/topic_explorer_screen.dart';
import '../../shared/widgets/coming_soon_screen.dart';
import 'route_names.dart';
import 'route_paths.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen(authNotifierProvider, (_, __) => notifyListeners());
    _ref.listen(onboardingCompletedProvider, (_, __) => notifyListeners());
    _ref.listen(isPasswordRecoveryProvider, (_, __) => notifyListeners());
  }
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  return RouterNotifier(ref);
});

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RoutePaths.splash,
    refreshListenable: notifier,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final currentPath = state.uri.path;
      final isRecovery = ref.read(isPasswordRecoveryProvider);
      final isRecoveryPath = currentPath == RoutePaths.resetPassword;

      final isRecoveryUrl = kIsWeb &&
          (Uri.base.fragment.contains('type=recovery') ||
              Uri.base.queryParameters['type'] == 'recovery' ||
              Uri.base.toString().contains('type=recovery') ||
              state.uri.fragment.contains('type=recovery') ||
              state.uri.queryParameters['type'] == 'recovery');

      // Priority 0: Password Recovery Flow
      if (isRecovery || isRecoveryUrl) {
        if (!isRecovery) {
          ref.read(isPasswordRecoveryProvider.notifier).state = true;
        }
        if (isRecoveryPath) {
          return null;
        }
        return RoutePaths.resetPassword;
      }

      final onboardingState = ref.read(onboardingCompletedProvider);
      final authState = ref.read(authNotifierProvider);

      // Wait until initial local storage checks finish
      if (onboardingState.isLoading || authState.isLoading) {
        return null;
      }

      final isOnboardingDone = onboardingState.value ?? false;
      final user = authState.value;
      final isAuthenticated = user != null;

      final isAuthPath =
          currentPath == RoutePaths.login || currentPath == RoutePaths.signup;
      final isSplashOrOnboarding =
          currentPath == RoutePaths.splash ||
          currentPath == RoutePaths.onboarding;

      // 1. First launch -> Onboarding
      if (!isOnboardingDone) {
        if (currentPath == RoutePaths.splash ||
            currentPath == RoutePaths.onboarding) {
          return null;
        }
        return RoutePaths.onboarding;
      }

      // 2. Unauthenticated user -> Login
      if (!isAuthenticated) {
        if (isAuthPath || isSplashOrOnboarding) {
          return null;
        }
        return RoutePaths.login;
      }

      // 3. Authenticated user on auth/splash screen -> Home Dashboard
      if (isAuthPath ||
          isSplashOrOnboarding ||
          currentPath == RoutePaths.profileType) {
        return RoutePaths.home;
      }

      return null;
    },
    routes: [
      // Splash
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),

      // Onboarding
      GoRoute(
        path: RoutePaths.onboarding,
        name: RouteNames.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),

      // Auth Routes
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.signup,
        name: RouteNames.signup,
        builder: (context, state) {
          final emailFromQuery = state.uri.queryParameters['email'];
          final emailFromExtra = state.extra as String?;
          return SignupScreen(
            initialEmail: emailFromExtra ?? emailFromQuery,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.resetPassword,
        name: RouteNames.resetPassword,
        builder: (context, state) => const ResetPasswordScreen(),
      ),

      // Profile Type
      GoRoute(
        path: RoutePaths.profileType,
        name: RouteNames.profileType,
        builder: (context, state) => const ProfileTypeScreen(),
      ),

      GoRoute(
        path: RoutePaths.taskDetails,
        name: RouteNames.taskDetails,
        builder: (_, state) => TaskDetailsScreen(taskId: state.pathParameters['taskId']!),
      ),

      // Main Stateful Shell with 5 branches
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: Home
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.home,
                name: RouteNames.home,
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),

          // Branch 1: Study (Study Planner Overview / Calendar)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.study,
                name: RouteNames.study,
                builder: (context, state) => const RevisionCalendarScreen(),
                routes: [
                  GoRoute(
                    path: 'quiz-sessions/:planId',
                    name: 'studyQuizSessions',
                    builder: (context, state) => StudyQuizSessionsScreen(
                      planId: state.pathParameters['planId']!,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Branch 2: Tasks
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.tasks,
                name: RouteNames.tasks,
                builder: (context, state) => TasksScreen(initialTaskId: state.uri.queryParameters['taskId'], completeInitialTask: state.uri.queryParameters['completeTask'] == 'true'),
              ),
            ],
          ),

          // Branch 3: Documents / Library
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.documents,
                name: RouteNames.documents,
                builder: (context, state) => const DocumentsScreen(),
              ),
            ],
          ),
        ],
      ),

      // Sub-screens (Detail & Push Navigation)
      GoRoute(
        path: RoutePaths.profile,
        name: RouteNames.profile,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: RoutePaths.notifications,
        name: RouteNames.notifications,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: RoutePaths.analytics,
        name: RouteNames.analytics,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const AnalyticsScreen(),
      ),
      GoRoute(
        path: RoutePaths.plagiarism,
        name: RouteNames.plagiarism,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => PlagiarismScreen(documentId: state.uri.queryParameters['documentId']),
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),

      // Summary Workspace Route (Single Unified Text Summarizer)
      GoRoute(
        path: RoutePaths.summarize,
        name: RouteNames.summarize,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          UploadFileInfo? initialFile;
          String? initialText;
          String? initialDocumentId;
          SummarySource? initialSource;

          if (state.extra is UploadFileInfo) {
            initialFile = state.extra as UploadFileInfo;
          } else if (state.extra is SummarySource) {
            initialSource = state.extra as SummarySource;
          } else if (state.extra is String) {
            initialText = state.extra as String;
          } else if (state.extra is Map<String, dynamic>) {
            final map = state.extra as Map<String, dynamic>;
            initialFile = map['file'] as UploadFileInfo?;
            initialText =
                map['initialText'] as String? ?? map['text'] as String?;
            initialDocumentId =
                map['documentId'] as String? ?? map['id'] as String?;
            initialSource = map['source'] as SummarySource?;
          }

          final queryText = state.uri.queryParameters['text'];
          if (queryText != null && queryText.isNotEmpty) {
            initialText = queryText;
          }

          return SummaryWorkspaceScreen(
            initialFile: initialFile,
            initialText: initialText,
            initialDocumentId: initialDocumentId,
            initialSource: initialSource,
          );
        },
      ),

      // Screens 10-16 Detail Routes
      GoRoute(
        path: RoutePaths.uploadDocument,
        name: RouteNames.uploadDocument,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const UploadDocumentScreen(),
      ),
      GoRoute(
        path: RoutePaths.documentProcessing,
        name: RouteNames.documentProcessing,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          return DocumentProcessingScreen(documentId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.documentDetails,
        name: RouteNames.documentDetails,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          return DocumentDetailsScreen(documentId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.documentPreview,
        name: RouteNames.documentPreview,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          return DocumentPreviewScreen(documentId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.summaryOptions,
        name: RouteNames.summaryOptions,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          final source = state.extra is SummarySource
              ? state.extra as SummarySource
              : null;
          return SummaryWorkspaceScreen(
            initialDocumentId: id,
            initialSource: source,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.summaryHistory,
        name: RouteNames.summaryHistory,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SummaryHistoryScreen(),
      ),
      GoRoute(
        path: RoutePaths.generatedSummary,
        name: RouteNames.generatedSummary,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          final source = state.extra is SummarySource
              ? state.extra as SummarySource
              : null;
          return GeneratedSummaryScreen(documentId: id, initialSource: source);
        },
      ),
      GoRoute(
        path: RoutePaths.actionItems,
        name: RouteNames.actionItems,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          final extraMap = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : (state.extra is Map ? Map<String, dynamic>.from(state.extra as Map) : null);
          final title = extraMap?['title'] as String?;
          final keyPoints = extraMap?['keyPoints'] as List<String>?;
          return ActionItemsScreen(
            documentId: id,
            initialTitle: title,
            initialKeyPoints: keyPoints,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.keyConcepts,
        name: RouteNames.keyConcepts,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          return KeyConceptsScreen(documentId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.mcqGenerator,
        name: RouteNames.mcqGenerator,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          return McqGeneratorScreen(documentId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.mcqPractice,
        name: RouteNames.mcqPractice,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId'] ?? '';
          return McqPracticeScreen(sessionId: sessionId);
        },
      ),
      GoRoute(
        path: RoutePaths.answerExplanation,
        name: RouteNames.answerExplanation,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId'] ?? '';
          final qIndex =
              int.tryParse(state.uri.queryParameters['questionIndex'] ?? '0') ??
              0;
          return AnswerExplanationScreen(
            sessionId: sessionId,
            questionIndex: qIndex,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.flashcards,
        name: RouteNames.flashcards,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          return FlashcardsScreen(documentId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.practiceResults,
        name: RouteNames.practiceResults,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId'] ?? '';
          return PracticeResultsScreen(sessionId: sessionId);
        },
      ),
      GoRoute(
        path: '/study-plans/:planId/sessions/:sessionId',
        name: 'studySession',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => StudySessionScreen(
          planId: state.pathParameters['planId']!,
          sessionId: state.pathParameters['sessionId']!,
          fromNotification: state.uri.queryParameters['notification'] == '1',
          fromInbox: state.uri.queryParameters['inbox'] == '1',
          fromQuizSessions: state.uri.queryParameters['quizSessions'] == '1',
          questionId: state.uri.queryParameters['question'],
        ),
      ),
      GoRoute(
        path: RoutePaths.studyPlanSetup,
        name: RouteNames.studyPlanSetup,
        parentNavigatorKey: rootNavigatorKey,
        onExit: kIsWeb
            ? (context, state) {
                if (ref.read(authNotifierProvider).valueOrNull == null ||
                    ref.read(isPasswordRecoveryProvider)) {
                  return true;
                }
                return StudyPlanSetupScreen.onBrowserRouteExit(context, state);
              }
            : null,
        builder: (context, state) {
          final extraMap = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : (state.extra is Map ? Map<String, dynamic>.from(state.extra as Map) : null);

          final id = state.uri.queryParameters['id'] ?? extraMap?['id'] as String?;
          final stepStr = state.uri.queryParameters['step'];
          final step = int.tryParse(stepStr ?? '') ?? (extraMap?['step'] as int? ?? 0);
          final title = extraMap?['title'] as String?;
          final overview = extraMap?['overview'] as String?;
          final keyPoints = extraMap?['keyPoints'] as List<String>?;
          final sourceType = extraMap?['sourceType'] as String?;

          return StudyPlanSetupScreen(
            key: StudyPlanSetupScreen.routeKey(state),
            documentId: id,
            initialStep: step,
            documentTitle: title,
            overview: overview,
            keyPoints: keyPoints,
            sourceType: sourceType,
            summaryId: state.uri.queryParameters['summaryId'],
            editPlanId: state.uri.queryParameters['planId'],
          );
        },
      ),
      GoRoute(
        path: RoutePaths.revisionCalendar,
        name: RouteNames.revisionCalendar,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const RevisionCalendarScreen(),
      ),
      GoRoute(
        path: RoutePaths.smartRecallSetup,
        name: RouteNames.smartRecallSetup,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SmartRecallSetupScreen(),
      ),
      GoRoute(
        path: RoutePaths.recall,
        name: RouteNames.recall,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SmartRecallDashboardScreen(),
      ),

      GoRoute(
        path: RoutePaths.subjects,
        name: RouteNames.subjects,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const SubjectLibraryScreen(),
      ),
      GoRoute(
        path: RoutePaths.chapters,
        name: RouteNames.chapters,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'doc-1';
          return ChapterExplorerScreen(documentId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.topics,
        name: RouteNames.topics,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final chapterId = state.pathParameters['chapterId'] ?? 'chap-101';
          return TopicExplorerScreen(chapterId: chapterId);
        },
      ),
      GoRoute(
        path: RoutePaths.dailyStudyGoals,
        name: RouteNames.dailyStudyGoals,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const DailyStudyGoalsScreen(),
      ),
      GoRoute(
        path: RoutePaths.comingSoon,
        name: RouteNames.comingSoon,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final title =
              state.uri.queryParameters['title'] ?? 'Feature Coming Soon';
          final desc =
              state.uri.queryParameters['desc'] ??
              'This feature is part of upcoming phase modules and will be integrated with full AI capabilities.';
          return ComingSoonScreen(title: title, description: desc);
        },
      ),
      GoRoute(
        path: '/study-center',
        name: 'studyCenter',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => StudyScreen(documentId: state.uri.queryParameters['documentId']),
      ),
    ],
  );
});
