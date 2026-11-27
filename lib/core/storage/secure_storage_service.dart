import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Secure token storage service leveraging platform encrypted keychains
/// (Keychain on iOS/macOS, EncryptedSharedPreferences on Android) with a
/// graceful in-memory fallback for widget tests and unsupported environments.
class SecureStorageService {
  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = {};
  bool _useFallback = false;

  static const String keyAccessToken = 'auth_access_token';
  static const String keyRefreshToken = 'auth_refresh_token';

  SecureStorageService({FlutterSecureStorage? storage, bool useFallback = false})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
            ),
        _useFallback = useFallback;

  Future<void> write(String key, String value) async {
    if (_useFallback) {
      _memoryFallback[key] = value;
      return;
    }
    try {
      await _storage.write(key: key, value: value).timeout(const Duration(milliseconds: 500));
    } catch (e) {
      debugPrint('[SecureStorageService] Native storage failed ($e). Falling back to memory.');
      _useFallback = true;
      _memoryFallback[key] = value;
    }
  }

  Future<String?> read(String key) async {
    if (_useFallback) {
      return _memoryFallback[key];
    }
    try {
      return await _storage.read(key: key).timeout(const Duration(milliseconds: 500));
    } catch (e) {
      debugPrint('[SecureStorageService] Native read failed ($e). Falling back to memory.');
      _useFallback = true;
      return _memoryFallback[key];
    }
  }

  Future<void> delete(String key) async {
    if (_useFallback) {
      _memoryFallback.remove(key);
      return;
    }
    try {
      await _storage.delete(key: key).timeout(const Duration(milliseconds: 500));
      _memoryFallback.remove(key);
    } catch (e) {
      _useFallback = true;
      _memoryFallback.remove(key);
    }
  }

  Future<void> clearAll() async {
    if (_useFallback) {
      _memoryFallback.clear();
      return;
    }
    try {
      await _storage.deleteAll().timeout(const Duration(milliseconds: 500));
      _memoryFallback.clear();
    } catch (e) {
      _useFallback = true;
      _memoryFallback.clear();
    }
  }

  // Token helper methods
  Future<void> saveTokens({required String accessToken, String? refreshToken}) async {
    await write(keyAccessToken, accessToken);
    if (refreshToken != null) {
      await write(keyRefreshToken, refreshToken);
    } else {
      await delete(keyRefreshToken);
    }
  }

  Future<String?> getAccessToken() async {
    return await read(keyAccessToken);
  }

  Future<String?> getRefreshToken() async {
    return await read(keyRefreshToken);
  }

  Future<void> clearTokens() async {
    await delete(keyAccessToken);
    await delete(keyRefreshToken);
  }

  Future<bool> hasToken() async {
    final token = await getAccessToken();
    return token != null && token.isNotEmpty;
  }
}
