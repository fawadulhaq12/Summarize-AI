import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/entities/user_entity.dart';

final authNotifierProvider = AsyncNotifierProvider<AuthNotifier, UserEntity?>(
  () {
    return AuthNotifier();
  },
);

class AuthNotifier extends AsyncNotifier<UserEntity?> {
  @override
  Future<UserEntity?> build() async {
    final repo = ref.watch(authRepositoryProvider);
    return await repo.getCurrentUser();
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      return await repo.login(email: email, password: password);
    });
  }

  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      return await repo.signUp(
        fullName: fullName,
        email: email,
        password: password,
      );
    });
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
    String? avatarUrl,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      return await repo.updateProfile(
        fullName: fullName,
        email: email,
        avatarUrl: avatarUrl,
      );
    });
  }

  Future<void> signOut() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      await repo.signOut();
      return null;
    });
  }
}

final isAuthenticatedProvider = Provider<bool>((ref) {
  final authState = ref.watch(authNotifierProvider);
  return authState.value != null;
});
