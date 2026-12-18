import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:summarizeai/app/router/route_names.dart';
import 'package:summarizeai/app/router/route_paths.dart';
import 'package:summarizeai/app/theme/app_theme.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/core/widgets/app_text_field.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';
import 'package:summarizeai/features/authentication/domain/repositories/auth_repository.dart';
import 'package:summarizeai/features/authentication/presentation/providers/auth_provider.dart';
import 'package:summarizeai/features/authentication/presentation/screens/login_screen.dart';
import 'package:summarizeai/features/authentication/presentation/screens/reset_password_screen.dart';
import 'package:summarizeai/features/authentication/presentation/screens/signup_screen.dart';
import 'package:summarizeai/shared/providers/core_providers.dart';

const _emailError = 'Enter a valid email address.';
const _requiredPassword = 'Password is required.';
const _weakPassword = 'Use at least 8 characters with letters and numbers.';
const _mismatch = 'Passwords do not match.';

class _RecordingAuthRepository extends Fake implements AuthRepository {
  final logins = <({String email, String password})>[];
  final signups = <String>[];
  final resetEmails = <String>[];
  final updatedPasswords = <String>[];
  Completer<UserEntity>? loginResponse;
  bool signedOut = false;

  @override
  Future<UserEntity?> getCurrentUser() async => null;

  @override
  Future<UserEntity> login({required String email, required String password}) {
    logins.add((email: email, password: password));
    return loginResponse?.future ??
        Future.value(
          UserEntity(
            id: 'test-user',
            email: email,
            fullName: 'Test User',
            createdAt: DateTime.utc(2031, 4, 12),
          ),
        );
  }

  @override
  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    signups.add(email);
  }

  @override
  Future<void> sendPasswordResetEmail(
    String email, {
    String? redirectTo,
  }) async {
    resetEmails.add(email);
  }

  @override
  Future<void> updatePasswordWithoutCurrentPassword({
    required String newPassword,
  }) async {
    updatedPasswords.add(newPassword);
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
  }
}

Future<void> _openAuth(
  WidgetTester tester,
  _RecordingAuthRepository repository, {
  String location = RoutePaths.login,
  bool recoveryDialog = false,
}) async {
  tester.view.physicalSize = Size(recoveryDialog ? 640 : 460, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        name: RouteNames.login,
        path: RoutePaths.login,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        name: RouteNames.signup,
        path: RoutePaths.signup,
        builder: (_, _) => const SignupScreen(),
      ),
      GoRoute(
        path: RoutePaths.resetPassword,
        builder: (_, _) => const ResetPasswordScreen(),
      ),
      GoRoute(
        name: RouteNames.home,
        path: RoutePaths.home,
        builder: (_, _) => const Scaffold(body: Text('Signed in')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repository),
        supabaseClientProvider.overrideWithValue(null),
        secureStorageServiceProvider.overrideWithValue(
          SecureStorageService(useFallback: true),
        ),
        isPasswordRecoveryProvider.overrideWith((ref) => recoveryDialog),
      ],
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _field(String label, {bool dialog = false}) {
  final labelled = find.widgetWithText(AppTextField, label);
  return find.descendant(
    of: dialog
        ? find.descendant(of: find.byType(AlertDialog), matching: labelled)
        : labelled,
    matching: find.byType(TextFormField),
  );
}

void _expectError(WidgetTester tester, Finder field, String? message) {
  expect(tester.state<FormFieldState<String>>(field).errorText, message);
  final decorator = find.descendant(
    of: field,
    matching: find.byType(InputDecorator),
  );
  expect(
    tester.widget<InputDecorator>(decorator).decoration.errorText,
    message,
  );
}

Future<void> _type(WidgetTester tester, Finder field, String value) async {
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('sign-in validates on blur and clears each corrected field', (
    tester,
  ) async {
    final repository = _RecordingAuthRepository();
    await _openAuth(tester, repository);
    final email = _field('Email');
    final password = _field('Password');
    _expectError(tester, email, null);
    _expectError(tester, password, null);

    await _type(tester, email, 'x');
    _expectError(tester, email, null);
    _expectError(tester, password, null);

    await _tap(tester, password);
    _expectError(tester, email, _emailError);
    _expectError(tester, password, null);
    await _type(tester, password, 'x');
    _expectError(tester, password, null);

    await _tap(tester, email);
    _expectError(tester, password, 'Use at least 6 characters.');
    await _type(tester, email, '  User@Example.com  ');
    _expectError(tester, email, null);
    _expectError(tester, password, 'Use at least 6 characters.');
      await _type(tester, email, 'user@example');
      _expectError(tester, email, _emailError);
      await _type(tester, email, '  User@Example.com  ');
      _expectError(tester, email, null);
    await _type(tester, password, 'ValidPassword42');
    _expectError(tester, password, null);
    expect(repository.logins, isEmpty);

    await _tap(tester, find.text('Sign In'));
    expect(repository.logins.single, (
      email: 'user@example.com',
      password: 'ValidPassword42',
    ));
    expect(find.text('Signed in'), findsOneWidget);
  });

  testWidgets(
    'sign-in submit checks both fields and waits for the auth response',
    (tester) async {
      final repository = _RecordingAuthRepository()
        ..loginResponse = Completer<UserEntity>();
      await _openAuth(tester, repository);
      final email = _field('Email');
      final password = _field('Password');
      await _tap(tester, find.text('Sign In'));
      _expectError(tester, email, _emailError);
      _expectError(tester, password, _requiredPassword);
      expect(repository.logins, isEmpty);
      expect(find.byType(SnackBar), findsNothing);

      await _type(tester, email, 'user@example.com');
      await _type(tester, password, 'Password42');
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(repository.logins, hasLength(1));
      expect(find.textContaining('Incorrect email or password'), findsNothing);

      repository.loginResponse!.completeError(
        Exception('Incorrect email or password'),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Incorrect email or password'),
        findsOneWidget,
      );
      _expectError(tester, email, null);
      _expectError(tester, password, null);
    },
  );

  testWidgets(
    'sign-up validates confirmation only after interaction or submit',
    (tester) async {
      final repository = _RecordingAuthRepository();
      await _openAuth(tester, repository, location: RoutePaths.signup);
      final name = _field('Full Name');
      final email = _field('Email');
      final password = _field('Password');
      final confirm = _field('Confirm Password');
      await _type(tester, name, '1');
      _expectError(tester, name, null);
      await _tap(tester, email);
      _expectError(tester, name, 'Enter a valid full name.');
      _expectError(tester, email, null);
      await _type(tester, name, 'Test User');
      await _type(tester, email, 'user@example.com');
      await _type(tester, password, 'Password42');
      _expectError(tester, confirm, null);

      await _tap(tester, find.text('Sign Up'));
      _expectError(tester, confirm, 'Confirm your password.');
      expect(repository.signups, isEmpty);
      await _type(tester, confirm, 'Password42');
      _expectError(tester, confirm, null);
      await _type(tester, password, 'UpdatedPass43');
      _expectError(tester, password, null);
      _expectError(tester, confirm, _mismatch);
      await _type(tester, confirm, 'UpdatedPass43');
      _expectError(tester, confirm, null);

      await _tap(tester, find.byType(Checkbox));
      await _tap(tester, find.text('Sign Up'));
      expect(repository.signups.single, 'user@example.com');
      expect(find.byType(LoginScreen), findsOneWidget);
    },
  );

  testWidgets(
    'forgot password keeps a prefilled invalid email quiet until submit',
    (tester) async {
      final repository = _RecordingAuthRepository();
      await _openAuth(tester, repository);
      await _type(tester, _field('Email'), 'x');
      await _tap(tester, find.text('Forgot Password?'));
      final email = _field('Email', dialog: true);
      _expectError(tester, email, null);
      await _type(tester, email, 'x@wrong');
      _expectError(tester, email, null);

      await _tap(tester, find.text('Send Reset Link'));
      _expectError(tester, email, _emailError);
      expect(repository.resetEmails, isEmpty);
      await _type(tester, email, 'user@example.com');
      _expectError(tester, email, null);
      await _tap(tester, find.text('Send Reset Link'));
      expect(repository.resetEmails.single, 'user@example.com');
      expect(find.byType(AlertDialog), findsNothing);
    },
  );

  for (final recoveryDialog in [false, true]) {
    testWidgets(
      'reset ${recoveryDialog ? 'dialog' : 'screen'} validates each field independently',
      (tester) async {
        final repository = _RecordingAuthRepository();
        await _openAuth(
          tester,
          repository,
          location: recoveryDialog
              ? RoutePaths.login
              : RoutePaths.resetPassword,
          recoveryDialog: recoveryDialog,
        );
        final password = _field(
          recoveryDialog ? 'New Password' : 'Enter New Password',
          dialog: recoveryDialog,
        );
        final confirm = _field('Confirm New Password', dialog: recoveryDialog);
        final submit = find.text(
          recoveryDialog ? 'Update Password' : 'Save New Password',
        );
        _expectError(tester, password, null);
        _expectError(tester, confirm, null);
        await _type(tester, password, 'a');
        _expectError(tester, password, null);
        _expectError(tester, confirm, null);

        await _tap(tester, confirm);
        _expectError(tester, password, _weakPassword);
        await _type(tester, confirm, 'WrongPassword42');
        _expectError(tester, confirm, null);
        await _tap(tester, submit);
        _expectError(tester, confirm, _mismatch);
        expect(repository.updatedPasswords, isEmpty);

        await _type(tester, password, 'StrongPassword42');
        _expectError(tester, password, null);
        await _type(tester, confirm, 'StrongPassword42');
        _expectError(tester, confirm, null);
        await _tap(tester, submit);
        expect(repository.updatedPasswords.single, 'StrongPassword42');
        expect(repository.signedOut, isTrue);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  }
}
