import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/domain/entities/user_entity.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../domain/models/user_experience_mode.dart';

const String _keyUserExperienceMode = 'user_experience_mode';

class ExperienceModeNotifier extends StateNotifier<UserExperienceMode> {
  final Ref _ref;

  ExperienceModeNotifier(this._ref) : super(UserExperienceMode.study) {
    _initializeMode();
  }

  void _initializeMode() {
    try {
      final storage = _ref.read(storageServiceProvider);
      final saved = storage.getString(_keyUserExperienceMode);
      if (saved != null) {
        if (saved == UserExperienceMode.work.name) {
          state = UserExperienceMode.work;
          return;
        } else if (saved == UserExperienceMode.study.name) {
          state = UserExperienceMode.study;
          return;
        }
      }
    } catch (_) {
      // In test or before storage initialization, fallback to auth profile
    }

    // Default based on active user profile type
    final user = _ref.read(authNotifierProvider).value;
    if (user?.profileType == ProfileType.professional) {
      state = UserExperienceMode.work;
    } else {
      state = UserExperienceMode.study;
    }
  }

  Future<void> setMode(UserExperienceMode mode, {bool syncRemote = true}) async {
    state = mode;
    try {
      final storage = _ref.read(storageServiceProvider);
      await storage.setString(_keyUserExperienceMode, mode.name);
    } catch (_) {}

    if (syncRemote) {
      try {
        _ref.read(authRepositoryProvider).updateProfile(experienceMode: mode.name);
      } catch (_) {}
    }
  }

  void toggleMode() {
    final next = state == UserExperienceMode.study
        ? UserExperienceMode.work
        : UserExperienceMode.study;
    setMode(next);
  }
}

final experienceModeProvider =
    StateNotifierProvider<ExperienceModeNotifier, UserExperienceMode>((ref) {
      return ExperienceModeNotifier(ref);
    });
