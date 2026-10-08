import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:summarizeai/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';

void main() {
  late StorageService storage;
  late AuthLocalDataSource localDataSource;
  late AuthRepositoryImpl authRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = StorageService(prefs);
    localDataSource = AuthLocalDataSourceImpl(storage);
    authRepo = AuthRepositoryImpl(localDataSource);
  });

  test('Initial state has no logged in user', () async {
    final user = await authRepo.getCurrentUser();
    expect(user, isNull);
  });

  test('Login succeeds with valid email and password', () async {
    final user = await authRepo.login(
      email: 'test@recallai.com',
      password: 'password123',
    );

    expect(user.email, 'test@recallai.com');
    final savedUser = await authRepo.getCurrentUser();
    expect(savedUser, isNotNull);
    expect(savedUser!.email, 'test@recallai.com');
  });

  test('SignUp creates user and saves to storage', () async {
    final user = await authRepo.signUp(
      fullName: 'Jane Doe',
      email: 'jane@example.com',
      password: 'securepassword',
    );

    expect(user.fullName, 'Jane Doe');
    expect(user.email, 'jane@example.com');
    expect(user.profileType, ProfileType.student);
  });

  test('Update profile type updates user in storage', () async {
    await authRepo.signUp(
      fullName: 'Alex Student',
      email: 'student@example.com',
      password: 'password123',
    );

    final updated = await authRepo.updateProfileType(ProfileType.student);
    expect(updated.profileType, ProfileType.student);

    final current = await authRepo.getCurrentUser();
    expect(current?.profileType, ProfileType.student);
  });

  test('SignOut clears user session', () async {
    await authRepo.login(email: 'user@example.com', password: 'password123');
    expect(await authRepo.getCurrentUser(), isNotNull);

    await authRepo.signOut();
    expect(await authRepo.getCurrentUser(), isNull);
  });

  test('Onboarding status persistence works', () async {
    expect(await authRepo.isOnboardingCompleted(), isFalse);
    await authRepo.setOnboardingCompleted(true);
    expect(await authRepo.isOnboardingCompleted(), isTrue);
  });
}
