import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide MultipartFile;
import '../../../../app/router/route_paths.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/secure_storage_service.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_datasource.dart';
import '../models/user_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthLocalDataSource _localDataSource;
  final DioClient _dioClient;
  final SecureStorageService _secureStorage;
  final SupabaseClient? _supabaseClient;
  bool _isRegistering = false;
  bool _isPasswordRecovery = false;

  @override
  bool get isRegistering => _isRegistering;

  @override
  bool get isPasswordRecovery => _isPasswordRecovery;

  @override
  void setPasswordRecovery(bool value) {
    _isPasswordRecovery = value;
  }

  AuthRepositoryImpl(
    this._localDataSource,
    this._dioClient,
    this._secureStorage, {
    SupabaseClient? supabaseClient,
  }) : _supabaseClient = supabaseClient;

  Future<UserModel> _syncProfileWithBackend({
    required String fallbackId,
    required String email,
    String? fullName,
  }) async {
    try {
      final res = await _dioClient.dio.get(ApiEndpoints.profileMe);
      if (res.statusCode == 200 && res.data != null) {
        return UserModel.fromJson(res.data as Map<String, dynamic>);
      }
    } catch (_) {
      // Backend may be offline or starting up
    }

    return UserModel(
      id: fallbackId,
      email: email,
      fullName: fullName ?? email.split('@').first,
      createdAt: DateTime.now(),
      profileType: ProfileType.student,
      experienceMode: 'study',
      themeMode: 'system',
      summaryLength: 'medium',
      notificationsEnabled: true,
    );
  }

  @override
  Future<UserEntity?> getCurrentUser() async {
    if (_supabaseClient != null) {
      final session = _supabaseClient.auth.currentSession;
      if (session != null) {
        await _secureStorage.saveTokens(
          accessToken: session.accessToken,
          refreshToken: session.refreshToken,
        );
        try {
          final res = await _dioClient.dio.get(ApiEndpoints.profileMe);
          if (res.statusCode == 200 && res.data != null) {
            final user = UserModel.fromJson(res.data as Map<String, dynamic>);
            await _localDataSource.saveUser(user);
            return user;
          }
        } on DioException catch (e) {
          if (e.response?.statusCode == 401) {
            try {
              await _supabaseClient.auth.signOut();
            } catch (_) {}
            await _secureStorage.clearTokens();
            await _localDataSource.clearUser();
            return null;
          }
        } catch (_) {}

        final cached = await _localDataSource.getUser();
        return cached?.id == session.user.id ? cached : null;
      }
    }

    final hasToken = await _secureStorage.hasToken();
    if (!hasToken) {
      return await _localDataSource.getUser();
    }

    try {
      final res = await _dioClient.dio.get(ApiEndpoints.profileMe);
      if (res.statusCode == 200 && res.data != null) {
        final user = UserModel.fromJson(res.data as Map<String, dynamic>);
        await _localDataSource.saveUser(user);
        return user;
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _secureStorage.clearTokens();
        await _localDataSource.clearUser();
        return null;
      }
      return await _localDataSource.getUser();
    } catch (_) {
      return await _localDataSource.getUser();
    }

    return await _localDataSource.getUser();
  }

  @override
  Future<UserEntity> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');

    if (cleanEmail.isEmpty || !emailRegex.hasMatch(cleanEmail)) {
      throw const ValidationFailure(
        'Please enter a valid email address in proper format (e.g., name@example.com).',
      );
    }
    if (password.length < 6) {
      throw const ValidationFailure(
        'Please enter your password (minimum 6 characters).',
      );
    }

    // Route login through backend first for accurate account existence check (404 vs 401)
    try {
      final res = await _dioClient.dio.post(
        ApiEndpoints.login,
        data: {
          'email': cleanEmail,
          'password': password,
        },
      );

      final data = res.data as Map<String, dynamic>;
      final accessToken = data['access_token'] as String?;
      final refreshToken = data['refresh_token'] as String?;

      if (accessToken != null) {
        await _secureStorage.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        );
      }

      // Hydrate local Supabase session if available
      if (_supabaseClient != null && refreshToken != null && refreshToken.isNotEmpty && !refreshToken.startsWith('mock_')) {
        try {
          await _supabaseClient.auth.setSession(refreshToken);
        } catch (_) {}
      }

      final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
      await _localDataSource.saveUser(user);
      return user;
    } on DioException catch (e) {
      // If backend responded with 404 or 401, rethrow the exact detail message
      if (e.response != null) {
        String msg = 'Invalid email or password.';
        final data = e.response?.data;
        if (data is Map && data['detail'] != null) {
          msg = data['detail'].toString();
        } else if (data is String && data.isNotEmpty) {
          msg = data;
        } else if (e.message != null && e.message!.isNotEmpty) {
          msg = e.message!;
        } else if (e.error != null) {
          msg = e.error.toString();
        }
        throw AuthFailure(msg);
      }

      // If backend is unreachable and Supabase client is configured, fallback to Supabase
      if (_supabaseClient != null) {
        try {
          final authResp = await _supabaseClient.auth.signInWithPassword(
            email: cleanEmail,
            password: password,
          );

          final session = authResp.session;
          final user = authResp.user;

          if (session == null || user == null) {
            throw const AuthFailure('Invalid email or password.');
          }

          await _secureStorage.saveTokens(
            accessToken: session.accessToken,
            refreshToken: session.refreshToken,
          );

          final userModel = await _syncProfileWithBackend(
            fallbackId: user.id,
            email: user.email ?? cleanEmail,
            fullName: user.userMetadata?['full_name'] as String?,
          );

          await _localDataSource.saveUser(userModel);
          return userModel;
        } on AuthException catch (supabaseErr) {
          final msg = supabaseErr.message.toLowerCase();
          if (msg.contains('invalid login credentials') || msg.contains('invalid grant')) {
            try {
              final check = await _supabaseClient
                  .from('profiles')
                  .select('id')
                  .eq('email', cleanEmail);
              if (check.isEmpty) {
                throw const AuthFailure(
                  'No account found with this email. Please sign up first to create an account.',
                );
              }
            } catch (inner) {
              if (inner is AuthFailure) rethrow;
            }
            throw const AuthFailure(
              'Incorrect email or password. Please check your credentials and try again.',
            );
          }
          if (msg.contains('email not confirmed')) {
            throw const AuthFailure('Please verify your email address before signing in.');
          }
          throw AuthFailure(supabaseErr.message);
        }
      }

      final msg = e.error?.toString() ?? e.message ?? 'Unable to connect to the server. Please check your connection and try again.';
      throw AuthFailure(msg);
    } catch (e) {
      if (e is Failure) rethrow;
      throw AuthFailure(e.toString());
    }
  }

  @override
  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();

    final nameRegex = RegExp(r"^[a-zA-Z\s'-]{2,50}$");
    if (cleanName.isEmpty || !nameRegex.hasMatch(cleanName)) {
      throw const ValidationFailure(
        'Please enter a valid full name (at least 2 letters, no numbers or special symbols).',
      );
    }

    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (cleanEmail.isEmpty || !emailRegex.hasMatch(cleanEmail)) {
      throw const ValidationFailure(
        'Please enter a valid email address in proper format (e.g., name@example.com).',
      );
    }

    final hasLetters = RegExp(r'[A-Za-z]').hasMatch(password);
    final hasNumbers = RegExp(r'[0-9]').hasMatch(password);
    if (password != password.trim() || password.length < 8 || !hasLetters || !hasNumbers) {
      throw const ValidationFailure(
        'Password must be at least 8 characters long and include both letters and numbers.',
      );
    }

    _isRegistering = true;
    try {
      if (_supabaseClient != null) {
        try {
          final authResp = await _supabaseClient.auth.signUp(
            email: cleanEmail,
            password: password,
            data: {'full_name': cleanName},
            emailRedirectTo: kIsWeb && Uri.base.scheme == 'https'
                ? Uri.base.origin
                : null,
          );

          final user = authResp.user;
          if (user == null) {
            throw const AuthFailure('Registration failed. Please try again.');
          }

          // Fix 1: Immediately sign out any auto-created session so the user must sign in manually
          try {
            await _supabaseClient.auth.signOut();
          } catch (_) {}
          await _secureStorage.clearTokens();
          await _localDataSource.clearUser();
          return;
        } on AuthException catch (e) {
          final msg = e.message.toLowerCase();
          if (msg.contains('already registered') || e.statusCode == '422') {
            throw const AuthFailure('An account with this email address already exists.');
          }
          throw AuthFailure(e.message);
        } catch (e) {
          if (e is Failure) rethrow;
          throw AuthFailure('Registration failed: ${e.toString()}');
        }
      }

      // Direct backend signup fallback
      try {
        await _dioClient.dio.post(
          ApiEndpoints.signup,
          data: {
            'full_name': cleanName,
            'email': cleanEmail,
            'password': password,
          },
        );

        // Do not store session tokens on sign up
        await _secureStorage.clearTokens();
        await _localDataSource.clearUser();
      } on DioException catch (e) {
        final msg = e.error?.toString() ?? e.message ?? 'Registration failed.';
        throw AuthFailure(msg);
      } catch (e) {
        if (e is Failure) rethrow;
        throw AuthFailure(e.toString());
      }
    } finally {
      _isRegistering = false;
    }
  }

  @override
  Future<UserEntity> updateProfileType(ProfileType profileType) async {
    return await updateProfile(profileType: profileType.name);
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
    final payload = <String, dynamic>{};
    if (fullName != null) payload['full_name'] = fullName;
    if (email != null) payload['email'] = email;
    if (phone != null) payload['phone'] = phone;
    if (avatarUrl != null) payload['avatar_url'] = avatarUrl;
    if (profileType != null) payload['profile_type'] = profileType;
    if (experienceMode != null) payload['experience_mode'] = experienceMode;
    if (themeMode != null) payload['theme_mode'] = themeMode;
    if (summaryLength != null) payload['summary_length'] = summaryLength;
    if (notificationsEnabled != null) payload['notifications_enabled'] = notificationsEnabled;

    try {
      final res = await _dioClient.dio.patch(
        ApiEndpoints.profileMe,
        data: payload,
      );

      final updated = UserModel.fromJson(res.data as Map<String, dynamic>);
      await _localDataSource.saveUser(updated);
      return updated;
    } catch (_) {
      if (avatarUrl != null) {
        throw const AuthFailure('Could not save your profile photo. Please try again.');
      }
      // In offline mode, update cached user
      final current = await _localDataSource.getUser();
      ProfileType? parsedProfileType;
      if (profileType != null) {
        parsedProfileType = ProfileType.values.firstWhere(
          (e) => e.name == profileType,
          orElse: () => ProfileType.student,
        );
      }

      final fallbackUser = (current ??
              UserModel(
                id: 'usr_offline',
                email: email ?? 'user@example.com',
                fullName: fullName ?? 'User',
                createdAt: DateTime.now(),
              ))
          .copyWith(
        fullName: fullName,
        email: email,
        phone: phone,
        avatarUrl: avatarUrl,
        profileType: parsedProfileType,
        experienceMode: experienceMode,
        themeMode: themeMode,
        summaryLength: summaryLength,
        notificationsEnabled: notificationsEnabled,
      );

      await _localDataSource.saveUser(fallbackUser);
      return fallbackUser;
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const ValidationFailure('New password must be at least 6 characters long.');
    }

    if (_supabaseClient != null) {
      try {
        await _supabaseClient.auth.updateUser(
          UserAttributes(password: newPassword),
        );
        return;
      } on AuthException catch (e) {
        throw AuthFailure(e.message);
      } catch (e) {
        throw AuthFailure('Failed to update password: ${e.toString()}');
      }
    }

    try {
      await _dioClient.dio.post(
        ApiEndpoints.changePassword,
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
    } on DioException catch (e) {
      final msg = e.error?.toString() ?? e.message ?? 'Failed to update password.';
      throw AuthFailure(msg);
    } catch (e) {
      if (e is Failure) rethrow;
      throw AuthFailure(e.toString());
    }
  }

  @override
  Future<Map<String, bool>> getAvailableOAuthProviders() async {
    try {
      final res = await _dioClient.dio.get(ApiEndpoints.authProviders);
      if (res.statusCode == 200 && res.data is Map) {
        final data = res.data as Map;
        return {
          'google': data['google'] == true,
          'apple': data['apple'] == true,
        };
      }
    } catch (_) {
      // Backend may be offline or starting up
    }
    return {
      'google': _supabaseClient != null,
      'apple': false,
    };
  }

  @override
  Future<void> sendPasswordResetEmail(String email, {String? redirectTo}) async {
    final cleanEmail = email.trim().toLowerCase();
    final emailRegex = RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$');
    if (cleanEmail.isEmpty || !emailRegex.hasMatch(cleanEmail)) {
      throw const ValidationFailure(
        'Please enter a valid email address in proper format (e.g., name@example.com).',
      );
    }

    final targetRedirect = redirectTo ??
        (kIsWeb
            ? '${Uri.base.origin}${RoutePaths.resetPassword}'
            : 'io.supabase.recallai://reset-callback/');

    // Route through backend endpoint first for account existence check (404 if unregistered)
    try {
      await _dioClient.dio.post(
        ApiEndpoints.forgotPassword,
        data: {
          'email': cleanEmail,
          'redirect_to': targetRedirect,
        },
      );
      return;
    } on DioException catch (e) {
      if (e.response != null) {
        final msg = e.error?.toString() ?? e.message ?? 'Failed to send password reset email.';
        throw AuthFailure(msg);
      }

      // If backend is unreachable and Supabase client is configured, fallback to Supabase
      if (_supabaseClient != null) {
        try {
          await _supabaseClient.auth.resetPasswordForEmail(
            cleanEmail,
            redirectTo: targetRedirect,
          );
          return;
        } on AuthException catch (supabaseErr) {
          final errStr = supabaseErr.message;
          if (errStr.contains('Error sending recovery email') ||
              errStr.contains('over_email_send_rate_limit') ||
              supabaseErr.statusCode == '429') {
            throw const AuthFailure(
              'Email delivery rate limit reached. Supabase free tier allows only a few reset emails per hour. Please wait a few minutes before trying again.',
            );
          }
          throw AuthFailure(supabaseErr.message);
        }
      }

      throw const AuthFailure('Unable to connect to the server. Please check your connection and try again.');
    } catch (e) {
      if (e is Failure) rethrow;
      throw AuthFailure(e.toString());
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    if (_supabaseClient != null) {
      try {
        final redirectUrl =
            kIsWeb ? Uri.base.origin : 'io.supabase.recallai://login-callback/';
        await _supabaseClient.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: redirectUrl,
          authScreenLaunchMode:
              kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
          queryParams: {'prompt': 'select_account'},
        );
        return;
      } on AuthException catch (e) {
        final msg = e.message.toLowerCase();
        if (msg.contains('provider is not enabled') || msg.contains('unsupported provider')) {
          throw const AuthFailure('Google sign in is not enabled in your Supabase project dashboard.');
        }
        throw AuthFailure(e.message);
      } catch (e) {
        if (e is Failure) rethrow;
        throw AuthFailure('Google sign in failed: ${e.toString()}');
      }
    }
    throw const AuthFailure('Supabase authentication is not configured.');
  }

  @override
  Future<void> signInWithApple() async {
    if (_supabaseClient != null) {
      try {
        final redirectUrl =
            kIsWeb ? Uri.base.origin : 'io.supabase.recallai://login-callback/';
        await _supabaseClient.auth.signInWithOAuth(
          OAuthProvider.apple,
          redirectTo: redirectUrl,
          authScreenLaunchMode:
              kIsWeb ? LaunchMode.platformDefault : LaunchMode.externalApplication,
        );
        return;
      } on AuthException catch (e) {
        final msg = e.message.toLowerCase();
        if (msg.contains('provider is not enabled') || msg.contains('unsupported provider')) {
          throw const AuthFailure('Apple sign in is not enabled in your Supabase project dashboard.');
        }
        throw AuthFailure(e.message);
      } catch (e) {
        if (e is Failure) rethrow;
        throw AuthFailure('Apple sign in failed: ${e.toString()}');
      }
    }
    throw const AuthFailure('Supabase authentication is not configured.');
  }

  @override
  Future<void> updatePasswordWithoutCurrentPassword({
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw const ValidationFailure('New password must be at least 6 characters long.');
    }

    bool updated = false;
    String? lastError;

    // 1. Direct Supabase Auth client update
    if (_supabaseClient != null) {
      try {
        if (_supabaseClient.auth.currentSession == null && kIsWeb) {
          final fragment = Uri.base.fragment;
          final params = Uri.splitQueryString(fragment);
          final refreshToken = params['refresh_token'];
          if (refreshToken != null && refreshToken.isNotEmpty) {
            try {
              await _supabaseClient.auth.setSession(refreshToken);
            } catch (_) {}
          }
        }

        await _supabaseClient.auth.updateUser(
          UserAttributes(password: newPassword),
        );
        updated = true;
      } on AuthException catch (e) {
        lastError = e.message;
      } catch (e) {
        lastError = e.toString();
      }
    }

    // 2. Sync with backend endpoint POST /api/v1/auth/reset-password
    try {
      final res = await _dioClient.dio.post(
        ApiEndpoints.resetPassword,
        data: {'new_password': newPassword},
      );
      if (res.statusCode == 200) {
        updated = true;
      }
    } catch (e) {
      if (!updated) {
        if (e is DioException && e.response != null) {
          final data = e.response?.data;
          final msg = (data is Map && data['detail'] != null)
              ? data['detail'].toString()
              : e.message ?? 'Failed to update password.';
          throw AuthFailure(msg);
        }
      }
    }

    if (updated) {
      return;
    }

    if (lastError != null) {
      throw AuthFailure(lastError);
    }
    throw const AuthFailure('Failed to update password. Please request a new reset link.');
  }

  @override
  Future<UserEntity> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? mimeType,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: filename,
        ),
      });

      final res = await _dioClient.dio.post(
        ApiEndpoints.profileAvatar,
        data: formData,
      );

      final updated = UserModel.fromJson(res.data as Map<String, dynamic>);
      await _localDataSource.saveUser(updated);
      return updated;
    } on DioException catch (e) {
      final data = e.response?.data;
      final detail = data is Map ? data['detail'] : null;
      throw AuthFailure(detail is String ? detail : 'Could not upload your photo. Please try again.');
    } catch (e) {
      if (e is Failure) rethrow;
      throw AuthFailure(e.toString());
    }
  }

  @override
  Future<void> signOut() async {
    if (_supabaseClient != null) {
      try {
        await _supabaseClient.auth.signOut();
      } catch (_) {}
    }

    try {
      await _dioClient.dio.post(ApiEndpoints.logout);
    } catch (_) {}

    await _secureStorage.clearTokens();
    await _localDataSource.clearUser();
  }

  @override
  Future<bool> isOnboardingCompleted() async {
    return await _localDataSource.isOnboardingCompleted();
  }

  @override
  Future<void> setOnboardingCompleted(bool completed) async {
    await _localDataSource.setOnboardingCompleted(completed);
  }
}
