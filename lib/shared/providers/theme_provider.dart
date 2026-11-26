import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/storage_service.dart';
import 'core_providers.dart';

const String kThemePreferenceKey = 'settings_theme_preference';

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return ThemeModeNotifier(storage);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final StorageService _storage;

  ThemeModeNotifier(this._storage) : super(_loadInitialTheme(_storage));

  static ThemeMode _loadInitialTheme(StorageService storage) {
    final saved = storage.getString(kThemePreferenceKey);
    if (saved == 'Dark theme active' || saved == 'dark') {
      return ThemeMode.dark;
    } else if (saved == 'Light theme active' || saved == 'light') {
      return ThemeMode.light;
    } else {
      return ThemeMode.system;
    }
  }

  void setThemeMode(ThemeMode mode) {
    state = mode;
    final String stringValue;
    switch (mode) {
      case ThemeMode.dark:
        stringValue = 'Dark theme active';
        break;
      case ThemeMode.light:
        stringValue = 'Light theme active';
        break;
      case ThemeMode.system:
        stringValue = 'System default active';
        break;
    }
    _storage.setString(kThemePreferenceKey, stringValue);
  }

  String get label {
    switch (state) {
      case ThemeMode.dark:
        return 'Dark theme active';
      case ThemeMode.light:
        return 'Light theme active';
      case ThemeMode.system:
        return 'System default active';
    }
  }
}
