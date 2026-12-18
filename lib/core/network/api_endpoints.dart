import 'package:flutter/foundation.dart';

/// Centralized API endpoint registry for RecallAI FastAPI + Supabase backend.
class ApiEndpoints {
  ApiEndpoints._();

  /// Resolves the base URL dynamically based on platform and `--dart-define=API_BASE_URL`.
  /// Android emulator maps `10.0.2.2` to host machine `127.0.0.1`.
  /// A deployed web build can use a same-origin path such as `/api/v1`.
  /// Web and other platforms otherwise use `127.0.0.1` (localhost).
  static String get baseUrl {
    const definedUrl = String.fromEnvironment('API_BASE_URL');
    if (definedUrl.isNotEmpty) {
      if (kIsWeb && definedUrl.startsWith('/')) {
        return Uri.base.resolve(definedUrl).toString();
      }
      return definedUrl;
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://127.0.0.1:8000/api/v1';
  }

  // Auth endpoints
  static const String login = '/auth/login';
  static const String signup = '/auth/signup';
  static const String logout = '/auth/logout';
  static const String changePassword = '/auth/change-password';
  static const String resetPassword = '/auth/reset-password';
  static const String forgotPassword = '/auth/forgot-password';
  static const String authProviders = '/auth/providers';

  // Profile endpoints
  static const String profileMe = '/profile/me';
  static const String profileAvatar = '/profile/avatar';

  // Dashboard & Documents
  static const String dashboard = '/dashboard/overview';
  static const String documents = '/documents';
  static const String uploadDocument = '/documents/upload';

  // Summaries
  static const String summaries = '/summaries';
  static const String generateSummary = '/summaries/generate';

  // Study & AI
  static const String studySessions = '/study/sessions';
  static const String generateQuiz = '/ai/generate-quiz';
  static const String summarize = '/ai/summarize';
  static const String plagiarismCheck = '/ai/plagiarism-check';

  // Notifications
  static const String notifications = '/notifications';
}
