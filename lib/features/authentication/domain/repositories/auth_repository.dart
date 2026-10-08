import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<UserEntity?> getCurrentUser();
  Future<UserEntity> login({required String email, required String password});
  Future<UserEntity> signUp({
    required String fullName,
    required String email,
    required String password,
  });
  Future<UserEntity> updateProfileType(ProfileType profileType);
  Future<void> signOut();
  Future<bool> isOnboardingCompleted();
  Future<void> setOnboardingCompleted(bool completed);
}
