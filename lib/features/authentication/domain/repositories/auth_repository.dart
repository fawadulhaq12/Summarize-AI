import '../entities/user_entity.dart';

abstract class AuthRepository {
  bool get isRegistering;
  bool get isPasswordRecovery;
  void setPasswordRecovery(bool value);
  Future<UserEntity?> getCurrentUser();
  Future<UserEntity> login({required String email, required String password});
  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  });
  Future<UserEntity> updateProfileType(ProfileType profileType);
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
  });
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });
  Future<void> updatePasswordWithoutCurrentPassword({
    required String newPassword,
  });
  Future<void> sendPasswordResetEmail(String email, {String? redirectTo});
  Future<Map<String, bool>> getAvailableOAuthProviders();
  Future<void> signInWithGoogle();
  Future<void> signInWithApple();
  Future<UserEntity> uploadAvatar({
    required List<int> bytes,
    required String filename,
    String? mimeType,
  });
  Future<void> signOut();
  Future<bool> isOnboardingCompleted();
  Future<void> setOnboardingCompleted(bool completed);
}
