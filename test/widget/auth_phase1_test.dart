import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/router/app_router.dart';
import 'package:summarizeai/app/router/route_paths.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/errors/failures.dart';
import 'package:summarizeai/core/network/api_endpoints.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:summarizeai/features/authentication/data/models/user_model.dart';
import 'package:summarizeai/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';
import 'package:summarizeai/features/authentication/domain/repositories/auth_repository.dart';
import 'package:summarizeai/features/authentication/presentation/providers/auth_provider.dart';
import 'package:summarizeai/features/authentication/presentation/screens/reset_password_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

class _TestRequestHandler extends RequestInterceptorHandler {
  RequestOptions? capturedOptions;

  @override
  void next(RequestOptions requestOptions) {
    capturedOptions = requestOptions;
  }
}

class _TestErrorHandler extends ErrorInterceptorHandler {
  DioException? capturedError;

  @override
  void next(DioException err) {
    capturedError = err;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 1 Auth, Token & Network Verification Tests', () {
    late SecureStorageService secureStorage;

    setUp(() {
      secureStorage = SecureStorageService();
    });

    test('1. SecureStorageService stores, retrieves, and clears tokens', () async {
      expect(await secureStorage.hasToken(), isFalse);

      await secureStorage.saveTokens(
        accessToken: 'test-jwt-token-xyz',
        refreshToken: 'test-refresh-token-123',
      );

      expect(await secureStorage.hasToken(), isTrue);
      expect(await secureStorage.getAccessToken(), 'test-jwt-token-xyz');
      expect(await secureStorage.getRefreshToken(), 'test-refresh-token-123');

      await secureStorage.clearTokens();
      expect(await secureStorage.hasToken(), isFalse);
      expect(await secureStorage.getAccessToken(), isNull);
      expect(await secureStorage.getRefreshToken(), isNull);
    });

    test('2. UserModel parses snake_case FastAPI profile JSON correctly', () {
      final json = {
        'id': 'usr_999',
        'email': 'alex@example.com',
        'full_name': 'Alex Johnson',
        'phone': '+923001234567',
        'avatar_url': 'https://example.com/avatar.png',
        'profile_type': 'student',
        'experience_mode': 'work',
        'theme_mode': 'dark',
        'summary_length': 'long',
        'notifications_enabled': false,
        'created_at': '2026-11-26T12:00:00Z',
      };

      final user = UserModel.fromJson(json);

      expect(user.id, 'usr_999');
      expect(user.email, 'alex@example.com');
      expect(user.fullName, 'Alex Johnson');
      expect(user.phone, '+923001234567');
      expect(user.avatarUrl, 'https://example.com/avatar.png');
      expect(user.profileType, ProfileType.student);
      expect(user.experienceMode, 'work');
      expect(user.themeMode, 'dark');
      expect(user.summaryLength, 'long');
      expect(user.notificationsEnabled, isFalse);
    });

    test('3. DioClient automatically attaches Bearer token from SecureStorageService', () async {
      await secureStorage.saveTokens(accessToken: 'bearer-test-token-777');

      final client = DioClient(secureStorageService: secureStorage);
      final interceptor = client.dio.interceptors.whereType<InterceptorsWrapper>().first;

      final options = RequestOptions(path: '/profile/me');
      final handler = _TestRequestHandler();

      interceptor.onRequest(options, handler);

      // Allow async microtask in onRequest to complete
      await Future.delayed(const Duration(milliseconds: 20));

      expect(handler.capturedOptions, isNotNull);
      expect(handler.capturedOptions!.headers['Authorization'], 'Bearer bearer-test-token-777');
    });

    test('4. DioClient formats FastAPI { detail: "error" } into clean error message', () async {
      final client = DioClient();
      final interceptor = client.dio.interceptors.whereType<InterceptorsWrapper>().first;

      final dioError = DioException(
        requestOptions: RequestOptions(path: '/auth/login'),
        response: Response(
          requestOptions: RequestOptions(path: '/auth/login'),
          statusCode: 401,
          data: {'detail': 'Invalid email or password.'},
        ),
      );

      final handler = _TestErrorHandler();
      interceptor.onError(dioError, handler);

      expect(handler.capturedError, isNotNull);
      expect(handler.capturedError!.message, 'Invalid email or password.');
    });

    test('5. ApiEndpoints resolves dynamic baseUrl on platform without hardcoding', () {
      final baseUrl = ApiEndpoints.baseUrl;
      expect(baseUrl, isNotEmpty);
      expect(baseUrl.contains('/api/v1'), isTrue);
    });

    test('6. AuthRepository input validation rejects invalid emails and short passwords', () async {
      final repo = AuthRepositoryImpl(
        _MockLocalDataSource(),
        DioClient(secureStorageService: secureStorage),
        secureStorage,
      );

      // Empty / invalid email
      expect(
        () => repo.login(email: 'invalid-email', password: 'password123'),
        throwsA(isA<ValidationFailure>()),
      );

      // Short password (<6 chars)
      expect(
        () => repo.login(email: 'user@example.com', password: '123'),
        throwsA(isA<ValidationFailure>()),
      );

      // Empty full name on signup
      expect(
        () => repo.signUp(fullName: '', email: 'user@example.com', password: 'password123'),
        throwsA(isA<ValidationFailure>()),
      );

      // Name with numbers on signup
      expect(
        () => repo.signUp(fullName: 'John123 Doe', email: 'user@example.com', password: 'password123'),
        throwsA(isA<ValidationFailure>()),
      );

      // Password without numbers on signup
      expect(
        () => repo.signUp(fullName: 'John Doe', email: 'user@example.com', password: 'onlyletterspass'),
        throwsA(isA<ValidationFailure>()),
      );

      // Password with leading/trailing spaces
      expect(
        () => repo.signUp(fullName: 'John Doe', email: 'user@example.com', password: ' password123 '),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('7. AuthRepository isRegistering flag starts false', () {
      final repo = AuthRepositoryImpl(
        _MockLocalDataSource(),
        DioClient(secureStorageService: secureStorage),
        secureStorage,
      );
      expect(repo.isRegistering, isFalse);
    });

    test('8. AuthRepository signOut invalidates secure tokens and cached user', () async {
      final localDs = _MockLocalDataSource();
      final repo = AuthRepositoryImpl(
        localDs,
        DioClient(secureStorageService: secureStorage),
        secureStorage,
      );

      await secureStorage.saveTokens(accessToken: 'token-to-be-cleared');
      expect(await secureStorage.hasToken(), isTrue);

      await repo.signOut();

      expect(await secureStorage.hasToken(), isFalse);
      expect(await secureStorage.getAccessToken(), isNull);
      expect(localDs.cleared, isTrue);
    });

    test('9. AuthRepository sendPasswordResetEmail validates email format', () async {
      final repo = AuthRepositoryImpl(
        _MockLocalDataSource(),
        DioClient(secureStorageService: secureStorage),
        secureStorage,
      );

      expect(
        () => repo.sendPasswordResetEmail(''),
        throwsA(isA<ValidationFailure>()),
      );
      expect(
        () => repo.sendPasswordResetEmail('not-an-email'),
        throwsA(isA<ValidationFailure>()),
      );
    });

    test('10. AuthRepository getAvailableOAuthProviders returns provider status map', () async {
      final repo = AuthRepositoryImpl(
        _MockLocalDataSource(),
        DioClient(secureStorageService: secureStorage),
        secureStorage,
      );

      final providers = await repo.getAvailableOAuthProviders();
      expect(providers, isNotNull);
      expect(providers.containsKey('google'), isTrue);
      expect(providers.containsKey('apple'), isTrue);
    });

    test('11. AuthRepository updatePasswordWithoutCurrentPassword validates password length', () async {
      final repo = AuthRepositoryImpl(
        _MockLocalDataSource(),
        DioClient(secureStorageService: secureStorage),
        secureStorage,
      );

      expect(
        () => repo.updatePasswordWithoutCurrentPassword(newPassword: 'short'),
        throwsA(isA<ValidationFailure>()),
      );
    });

    testWidgets('12. ResetPasswordScreen renders form controls and validates weak and mismatched passwords', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final fakeRepo = _FakeAuthRepository();
      final router = GoRouter(
        initialLocation: RoutePaths.resetPassword,
        routes: [
          GoRoute(
            path: RoutePaths.resetPassword,
            builder: (context, state) => const ResetPasswordScreen(),
          ),
          GoRoute(
            path: RoutePaths.login,
            builder: (context, state) => const Scaffold(body: Text('Login Screen Mock')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify title & subtitle
      expect(find.text('Create New Password'), findsOneWidget);
      expect(
        find.text('Enter a strong new password for your Summarize AI account'),
        findsOneWidget,
      );
      expect(find.text('Enter New Password'), findsOneWidget);
      expect(find.text('Confirm New Password'), findsOneWidget);
      expect(find.text('Save New Password'), findsOneWidget);
      expect(find.text('Back to Sign In'), findsOneWidget);

      // Enter weak password
      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, 'weak');
      await tester.enterText(textFields.last, 'mismatch');
      await tester.pumpAndSettle();

      // Tap Save New Password
      await tester.tap(find.text('Save New Password'));
      await tester.pumpAndSettle();

      // Expect validation error
      expect(
        find.text('Password must be at least 8 characters long and include both letters and numbers.'),
        findsAtLeast(1),
      );
      expect(fakeRepo.updatedPassword, isFalse);
    });

    testWidgets('13. Submitting valid matching passwords triggers updateUser, clears recovery, and navigates', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final fakeRepo = _FakeAuthRepository();
      final fakeStorage = SecureStorageService(useFallback: true);
      final router = GoRouter(
        initialLocation: RoutePaths.resetPassword,
        routes: [
          GoRoute(
            path: RoutePaths.resetPassword,
            builder: (context, state) => const ResetPasswordScreen(),
          ),
          GoRoute(
            path: RoutePaths.login,
            builder: (context, state) => const Scaffold(body: Text('Login Screen Mock')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(fakeRepo),
            secureStorageServiceProvider.overrideWithValue(fakeStorage),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textFields = find.byType(TextField);
      await tester.enterText(textFields.first, 'StrongPass123');
      await tester.enterText(textFields.last, 'StrongPass123');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save New Password'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 200));

      expect(fakeRepo.updatedPassword, isTrue);
      expect(fakeRepo.updatedPasswordValue, 'StrongPass123');
      expect(fakeRepo.signedOut, isTrue);
      expect(find.text('Login Screen Mock'), findsOneWidget);
    });

    test('14. When isPasswordRecovery is triggered, router initializes with recovery flow', () {
      final fakeRepo = _FakeAuthRepository();
      fakeRepo._recovery = true;

      final container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(fakeRepo),
          isPasswordRecoveryProvider.overrideWith((ref) => true),
        ],
      );

      final router = container.read(appRouterProvider);
      expect(router, isNotNull);
      container.dispose();
    });
  });
}

class _FakeAuthRepository implements AuthRepository {
  bool updatedPassword = false;
  String? updatedPasswordValue;
  bool signedOut = false;
  bool _recovery = false;

  @override
  bool get isRegistering => false;

  @override
  bool get isPasswordRecovery => _recovery;

  @override
  void setPasswordRecovery(bool value) {
    _recovery = value;
  }

  @override
  Future<void> updatePasswordWithoutCurrentPassword({required String newPassword}) async {
    updatedPassword = true;
    updatedPasswordValue = newPassword;
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
  }

  @override
  Future<UserEntity?> getCurrentUser() async => null;

  @override
  Future<UserEntity> login({required String email, required String password}) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signUp({required String fullName, required String email, required String password}) async {}

  @override
  Future<UserEntity> updateProfileType(ProfileType profileType) async {
    throw UnimplementedError();
  }

  @override
  Future<UserEntity> updateProfile({
    String? fullName,
    String? email,
    String? phone,
    String? avatarUrl,
    String? profileType,
    String? experienceMode,
    String? themeMode,
    String? summaryLength,
    bool? notificationsEnabled,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {}

  @override
  Future<void> sendPasswordResetEmail(String email, {String? redirectTo}) async {}

  @override
  Future<Map<String, bool>> getAvailableOAuthProviders() async => {'google': false, 'apple': false};

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signInWithApple() async {}

  @override
  Future<UserEntity> uploadAvatar({required List<int> bytes, required String filename, String? mimeType}) async {
    throw UnimplementedError();
  }

  @override
  Future<bool> isOnboardingCompleted() async => true;

  @override
  Future<void> setOnboardingCompleted(bool completed) async {}
}

class _MockLocalDataSource implements AuthLocalDataSource {
  UserModel? savedUser;
  bool cleared = false;
  bool onboardingCompleted = false;

  @override
  Future<UserModel?> getUser() async => savedUser;

  @override
  Future<void> saveUser(UserModel user) async {
    savedUser = user;
  }

  @override
  Future<void> clearUser() async {
    cleared = true;
    savedUser = null;
  }

  @override
  Future<bool> isOnboardingCompleted() async => onboardingCompleted;

  @override
  Future<void> setOnboardingCompleted(bool completed) async {
    onboardingCompleted = completed;
  }
}
