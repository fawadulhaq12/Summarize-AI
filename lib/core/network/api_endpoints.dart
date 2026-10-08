/// API endpoints for future FastAPI / PostgreSQL backend integration
class ApiEndpoints {
  ApiEndpoints._();

  static const String baseUrl = 'https://api.recallai.app/v1';

  // Auth
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String refreshToken = '/auth/refresh';
  static const String profile = '/auth/profile';

  // Dashboard & Documents
  static const String dashboard = '/dashboard/overview';
  static const String documents = '/documents';
  static const String uploadDocument = '/documents/upload';

  // Study & AI
  static const String studySessions = '/study/sessions';
  static const String generateQuiz = '/ai/generate-quiz';
  static const String summarize = '/ai/summarize';
  static const String plagiarismCheck = '/ai/plagiarism-check';

  // Notifications
  static const String notifications = '/notifications';
}
