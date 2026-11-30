import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:summarizeai/core/network/dio_client.dart';
import 'package:summarizeai/core/storage/secure_storage_service.dart';
import 'package:summarizeai/core/storage/storage_service.dart';
import 'package:summarizeai/features/authentication/data/datasources/auth_local_datasource.dart';
import 'package:summarizeai/features/authentication/data/models/user_model.dart';
import 'package:summarizeai/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';

class MockDioAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final data = jsonEncode({
      'id': 'mock-uid-1',
      'email': 'jane@example.com',
      'full_name': 'Jane Doe',
      'profile_type': 'student',
      'created_at': DateTime.now().toIso8601String(),
    });

    return ResponseBody.fromString(
      data,
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StorageService storage;
  late AuthLocalDataSource localDataSource;
  late AuthRepositoryImpl authRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = StorageService(prefs);
    localDataSource = AuthLocalDataSourceImpl(storage);

    final dio = Dio();
    dio.httpClientAdapter = MockDioAdapter();
    final dioClient = DioClient(dio: dio);

    authRepo = AuthRepositoryImpl(
      localDataSource,
      dioClient,
      SecureStorageService(),
    );
  });

  test('Initial state has no logged in user', () async {
    final user = await authRepo.getCurrentUser();
    expect(user, isNull);
  });

  test('SignUp completes without auto-logging in session', () async {
    await authRepo.signUp(
      fullName: 'Jane Doe',
      email: 'jane@example.com',
      password: 'SecurePassword123',
    );

    // Initial state after signup has no active session (requires sign in)
    expect(await authRepo.getCurrentUser(), isNull);
  });

  test('Update profile type updates user in storage', () async {
    await localDataSource.saveUser(
      UserModel(
        id: 'u-1',
        fullName: 'Alex Student',
        email: 'student@example.com',
        profileType: ProfileType.professional,
        createdAt: DateTime.now(),
      ),
    );

    final updated = await authRepo.updateProfileType(ProfileType.student);
    expect(updated.profileType, ProfileType.student);

    final current = await authRepo.getCurrentUser();
    expect(current?.profileType, ProfileType.student);
  });

  test('SignOut clears user session', () async {
    await localDataSource.saveUser(
      UserModel(
        id: 'u-2',
        fullName: 'User Two',
        email: 'user@example.com',
        profileType: ProfileType.student,
        createdAt: DateTime.now(),
      ),
    );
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
