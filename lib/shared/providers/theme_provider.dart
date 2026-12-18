import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/storage/storage_service.dart';
import 'core_providers.dart';

const String kThemePreferenceKey = 'settings_theme_preference';

ThemeMode themeModeFromPreference(String? value) =>
    switch (value?.toLowerCase()) {
      'dark' || 'dark theme active' => ThemeMode.dark,
      'system' || 'system default active' => ThemeMode.system,
      _ => ThemeMode.light,
    };

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  final storage = ref.watch(storageServiceProvider);
  return ThemeModeNotifier(storage, ref);
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final StorageService _storage;
  final Ref? _ref;

  ThemeModeNotifier(this._storage, [this._ref])
    : super(_loadInitialTheme(_storage));

  static ThemeMode _loadInitialTheme(StorageService storage) =>
      themeModeFromPreference(storage.getString(kThemePreferenceKey));

  void setThemeMode(ThemeMode mode, {bool syncRemote = true}) {
    state = mode;
    final stringValue = mode.name;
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
        return 'Light theme active';
      case ThemeMode.system:
        return 'System default active';
    }
  }
}
