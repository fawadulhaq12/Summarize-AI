import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/storage_service.dart';
import 'core_providers.dart';

const String kThemePreferenceKey = 'settings_theme_preference';

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return ThemeModeNotifier(storage, ref);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final StorageService _storage;
  final Ref? _ref;

  ThemeModeNotifier(this._storage, [this._ref]) : super(_loadInitialTheme(_storage));

  static ThemeMode _loadInitialTheme(StorageService storage) {
    final saved = storage.getString(kThemePreferenceKey);
    if (saved == 'Dark theme active' || saved == 'dark') {
      return ThemeMode.dark;
    } else {
      // Default to Light mode everywhere
      return ThemeMode.light;
    }
  }

  void setThemeMode(ThemeMode mode, {bool syncRemote = true}) {
    state = mode;
    final String stringValue = mode == ThemeMode.dark ? 'dark' : 'light';
    _storage.setString(kThemePreferenceKey, stringValue);

    if (syncRemote && _ref != null) {
      try {
        _ref.read(authRepositoryProvider).updateProfile(themeMode: stringValue);
      } catch (_) {}
    }
  }

  String get label {
    switch (state) {
      case ThemeMode.dark:
        return 'Dark theme active';
      case ThemeMode.light:
      case ThemeMode.system:
        return 'Light theme active';
    }
  }
}
