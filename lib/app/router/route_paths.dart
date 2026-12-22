/// Route path definitions for RecallAI
class RoutePaths {
  RoutePaths._();

  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String resetPassword = '/reset-password';
  static const String profileType = '/profile-type';

  // Main Tabs (Shell)
  static const String home = '/home';
  static const String documents = '/documents';
  static const String study = '/study';
  static const String recall = '/recall';
  static const String tasks = '/tasks';
  static const String profile = '/profile';

  // Details & Screens 9-16
  static const String notifications = '/notifications';
  static const String taskDetails = '/task-details/:taskId';
  static const String analytics = '/analytics';
  static const String plagiarism = '/plagiarism';
  static const String settings = '/settings';
  static const String summarize = '/summarize';
  static const String uploadDocument = '/upload-document';
  static const String aiAssistant = '/ai-assistant';
  static const String documentProcessing = '/documents/:id/processing';
  static const String documentDetails = '/documents/:id';
  static const String documentPreview = '/documents/:id/preview';
  static const String summaryOptions = '/documents/:id/summary-options';
  static const String summaryHistory = '/summaries/history';
  static const String generatedSummary = '/documents/:id/summary';
  static const String keyConcepts = '/documents/:id/concepts';
  static const String mcqGenerator = '/documents/:id/mcq-generator';
  static const String mcqPractice = '/quiz/:sessionId';
  static const String answerExplanation = '/quiz/:sessionId/explanation';
  static const String flashcards = '/documents/:id/flashcards';
  static const String practiceResults = '/quiz/:sessionId/results';
  static const String studyPlanSetup = '/study-plan-setup';
  static const String revisionCalendar = '/study/calendar';
  static const String smartRecallSetup = '/recall/setup';
  static const String dailyStudyGoals = '/study/goals';
  static const String subjects = '/subjects';
  static const String chapters = '/documents/:id/chapters';
  static const String topics = '/chapters/:chapterId/topics';
  static const String actionItems = '/documents/:id/action-items';
  static const String comingSoon = '/coming-soon';
}
