import 'dart:convert';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/storage/storage_service.dart';
import '../models/user_model.dart';

abstract class AuthLocalDataSource {
  Future<UserModel?> getUser();
  Future<void> saveUser(UserModel user);
  Future<void> clearUser();
  Future<bool> isOnboardingCompleted();
  Future<void> setOnboardingCompleted(bool completed);
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  final StorageService _storageService;

  AuthLocalDataSourceImpl(this._storageService);

  @override
  Future<UserModel?> getUser() async {
    final jsonStr = _storageService.getString(AppConstants.keyUserData);
    if (jsonStr == null) return null;
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      return UserModel.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveUser(UserModel user) async {
    final jsonStr = jsonEncode(user.toJson());
    await _storageService.setString(AppConstants.keyUserData, jsonStr);
    await _storageService.setString(
      AppConstants.keyAuthToken,
      'mock_jwt_token_${user.id}',
    );
  }

  @override
  Future<void> clearUser() async {
    await _storageService.remove(AppConstants.keyUserData);
    await _storageService.remove(AppConstants.keyAuthToken);
  }

  @override
  Future<bool> isOnboardingCompleted() async {
    return _storageService.getBool(AppConstants.keyOnboardingComplete) ?? false;
  }

  @override
  Future<void> setOnboardingCompleted(bool completed) async {
    await _storageService.setBool(
      AppConstants.keyOnboardingComplete,
      completed,
    );
  }
}
