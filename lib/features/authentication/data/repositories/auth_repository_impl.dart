import '../../../../core/errors/failures.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_datasource.dart';
import '../models/user_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthLocalDataSource _localDataSource;

  AuthRepositoryImpl(this._localDataSource);

  @override
  Future<UserEntity?> getCurrentUser() async {
    return await _localDataSource.getUser();
  }

  @override
  Future<UserEntity> login({
    required String email,
    required String password,
  }) async {
    // Simulate brief network delay
    await Future.delayed(const Duration(milliseconds: 600));

    if (email.trim().isEmpty || !email.contains('@')) {
      throw const ValidationFailure('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const ValidationFailure(
        'Password must be at least 6 characters long.',
      );
    }

    // Check if user was previously saved, or create mock user
    final existing = await _localDataSource.getUser();
    final user = UserModel(
      id: existing?.id ?? 'usr_101',
      email: email.trim(),
      fullName: existing?.email == email.trim()
          ? existing!.fullName
          : 'Alex Johnson',
      avatarUrl:
          existing?.avatarUrl ??
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
      profileType: existing?.profileType ?? ProfileType.student,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    await _localDataSource.saveUser(user);
    return user;
  }

  @override
  Future<UserEntity> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 600));

    if (fullName.trim().isEmpty) {
      throw const ValidationFailure('Full name is required.');
    }
    if (email.trim().isEmpty || !email.contains('@')) {
      throw const ValidationFailure('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw const ValidationFailure(
        'Password must be at least 6 characters long.',
      );
    }

    final user = UserModel(
      id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
      email: email.trim(),
      fullName: fullName.trim(),
      avatarUrl:
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
      profileType: ProfileType.student,
      createdAt: DateTime.now(),
    );

    await _localDataSource.saveUser(user);
    return user;
  }

  @override
  Future<UserEntity> updateProfileType(ProfileType profileType) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final currentUser = await _localDataSource.getUser();
    if (currentUser == null) {
      throw const AuthFailure('No active session found.');
    }

    final updated = currentUser.copyWith(profileType: profileType);
    await _localDataSource.saveUser(updated);
    return updated;
  }

  @override
  Future<UserEntity> updateProfile({
    String? fullName,
    String? email,
    String? avatarUrl,
  }) async {
    final currentUser = await _localDataSource.getUser();
    final updated = (currentUser ??
            UserModel(
              id: 'usr_101',
              email: email ?? 'alex.johnson@example.com',
              fullName: fullName ?? 'Alex Johnson',
              avatarUrl:
                  'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
              profileType: ProfileType.student,
              createdAt: DateTime.now(),
            ))
        .copyWith(
      fullName: fullName,
      email: email,
      avatarUrl: avatarUrl,
    );
    await _localDataSource.saveUser(updated);
    return updated;
  }

  @override
  Future<void> signOut() async {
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
