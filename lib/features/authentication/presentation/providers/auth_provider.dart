import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../../shared/providers/theme_provider.dart';
import '../../../profile/domain/models/user_experience_mode.dart';
import '../../../profile/presentation/providers/experience_mode_provider.dart';
import '../../../settings/presentation/providers/settings_provider.dart';
import '../../../summarizer/domain/models/summary_model.dart';
import '../../domain/entities/user_entity.dart';

final isPasswordRecoveryProvider = StateProvider<bool>((ref) {
  if (kIsWeb) {
    final uri = Uri.base;
    final full = uri.toString();
    if (uri.fragment.contains('type=recovery') ||
        uri.queryParameters['type'] == 'recovery' ||
        full.contains('type=recovery')) {
      return true;
    }
  }
  return false;
});

final authNotifierProvider = AsyncNotifierProvider<AuthNotifier, UserEntity?>(
  () {
    return AuthNotifier();
  },
);

class AuthNotifier extends AsyncNotifier<UserEntity?> {
  bool _isRegistering = false;

  bool get isPasswordRecovery => ref.read(isPasswordRecoveryProvider);

  void setPasswordRecovery(bool value) {
    ref.read(isPasswordRecoveryProvider.notifier).state = value;
    try {
      ref.read(authRepositoryProvider).setPasswordRecovery(value);
    } catch (_) {}
  }

  @override
  Future<UserEntity?> build() async {
    final repo = ref.watch(authRepositoryProvider);
    final supabaseClient = ref.watch(supabaseClientProvider);

    if (supabaseClient != null) {
      if (kIsWeb) {
        final uri = Uri.base;
        if (uri.fragment.contains('type=recovery') ||
            uri.queryParameters['type'] == 'recovery' ||
            uri.queryParameters.containsKey('code')) {
          try {
            await supabaseClient.auth.getSessionFromUrl(uri);
          } catch (_) {}
        }
      }
      final sub = supabaseClient.auth.onAuthStateChange.listen((data) async {
        if (_isRegistering || repo.isRegistering) {
          // Suppress auto-sign-in and other auth state modifications during registration
          return;
        }

        final event = data.event;
        if (event == AuthChangeEvent.signedOut) {
          state = const AsyncValue.data(null);
        } else if (event == AuthChangeEvent.tokenRefreshed && data.session != null) {
          ref.read(secureStorageServiceProvider).saveTokens(
                accessToken: data.session!.accessToken,
                refreshToken: data.session!.refreshToken,
              );
        } else if ((event == AuthChangeEvent.signedIn || event == AuthChangeEvent.initialSession) && data.session != null) {
          if (_isRegistering || repo.isRegistering) {
            return;
          }
          await ref.read(secureStorageServiceProvider).saveTokens(
                accessToken: data.session!.accessToken,
                refreshToken: data.session!.refreshToken,
              );
          final user = await repo.getCurrentUser();
          if (user != null) {
            _hydrateUserPreferences(user);
          }
          state = AsyncValue.data(user);
        } else if (event == AuthChangeEvent.passwordRecovery) {
          if (data.session != null) {
            await ref.read(secureStorageServiceProvider).saveTokens(
                  accessToken: data.session!.accessToken,
                  refreshToken: data.session!.refreshToken,
                );
          }
          ref.read(isPasswordRecoveryProvider.notifier).state = true;
        }
      });
      ref.onDispose(() {
        sub.cancel();
      });
    }

    final user = await repo.getCurrentUser();
    if (user != null) {
      _hydrateUserPreferences(user);
    }
    return user;
  }

  void _hydrateUserPreferences(UserEntity user) {
    try {
      // 1. Experience Mode
      if (user.experienceMode != null) {
        final mode = user.experienceMode?.toLowerCase() == 'work'
            ? UserExperienceMode.work
            : UserExperienceMode.study;
        ref.read(experienceModeProvider.notifier).setMode(mode, syncRemote: false);
      }

      // 2. Theme Mode - only hydrate if local preference is not set
      final savedTheme = ref.read(storageServiceProvider).getString(kThemePreferenceKey);
      if (savedTheme == null && user.themeMode != null) {
        final theme = themeModeFromPreference(user.themeMode);
        ref.read(themeModeProvider.notifier).setThemeMode(theme, syncRemote: false);
      }

      // 3. Summary Length
      if (user.summaryLength != null) {
        SummaryLength length;
        switch (user.summaryLength?.toLowerCase()) {
          case 'short':
            length = SummaryLength.short;
            break;
          case 'long':
            length = SummaryLength.long;
            break;
          default:
            length = SummaryLength.medium;
        }
        ref.read(summaryPreferenceProvider.notifier).setSummaryLength(length, syncRemote: false);
      }

      // 4. Notifications Enabled
      if (user.notificationsEnabled != null) {
        ref.read(notificationPreferenceProvider.notifier).setNotifications(
              user.notificationsEnabled!,
              syncRemote: false,
            );
      }
    } catch (_) {
      // Ignore errors in test environments where some providers are mocked
    }
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncValue.loading();
    try {
      final repo = ref.read(authRepositoryProvider);
      final user = await repo.login(email: email, password: password);
      _hydrateUserPreferences(user);
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _isRegistering = true;
    state = const AsyncValue.loading();
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.signUp(
        fullName: fullName,
        email: email,
        password: password,
      );
    } catch (error, stack) {
      state = AsyncValue.error(error, stack);
      rethrow;
    } finally {
      _isRegistering = false;
    }
    // Ensure AuthProvider remains strictly unauthenticated so user must log in
    state = const AsyncValue.data(null);
  }

  Future<void> updateProfileType(ProfileType profileType) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      return await repo.updateProfileType(profileType);
    });
  }

  Future<void> updateProfile({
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
    Future<UserEntity> save() {
      final repo = ref.read(authRepositoryProvider);
      return repo.updateProfile(
        fullName: fullName,
        email: email,
        phone: phone,
        avatarUrl: avatarUrl,
        profileType: profileType,
        experienceMode: experienceMode,
        themeMode: themeMode,
        summaryLength: summaryLength,
        notificationsEnabled: notificationsEnabled,
      );
    }

    if (avatarUrl != null) return _saveAvatar(save);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(save);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> updatePasswordWithoutCurrentPassword(String newPassword) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.updatePasswordWithoutCurrentPassword(
      newPassword: newPassword,
    );
  }

  Future<void> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? mimeType,
  }) async {
    return _saveAvatar(() => ref.read(authRepositoryProvider).uploadAvatar(
        bytes: bytes,
        filename: filename,
        mimeType: mimeType,
      ));
  }

  Future<void> _saveAvatar(Future<UserEntity> Function() save) async {
    final owner = state.valueOrNull?.id;
    final updated = await save();
    if (owner == updated.id && state.valueOrNull?.id == owner) {
      state = AsyncValue.data(updated);
    }
  }

  Future<void> sendPasswordResetEmail(String email, {String? redirectTo}) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.sendPasswordResetEmail(email, redirectTo: redirectTo);
  }

  Future<Map<String, bool>> getAvailableOAuthProviders() async {
    final repo = ref.read(authRepositoryProvider);
    return await repo.getAvailableOAuthProviders();
  }

  Future<void> signInWithGoogle() async {
    state = const AsyncValue.loading();
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.signInWithGoogle();
      final user = await repo.getCurrentUser();
      if (user != null) {
        _hydrateUserPreferences(user);
      }
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> signInWithApple() async {
    state = const AsyncValue.loading();
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.signInWithApple();
      final user = await repo.getCurrentUser();
      if (user != null) {
        _hydrateUserPreferences(user);
      }
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.signOut();
      ref.read(isPasswordRecoveryProvider.notifier).state = false;
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      rethrow;
    }
  }
}

final isAuthenticatedProvider = Provider<bool>((ref) {
  final authState = ref.watch(authNotifierProvider);
  return authState.value != null;
});
