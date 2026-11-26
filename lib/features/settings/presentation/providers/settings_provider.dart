import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/storage/storage_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../summarizer/domain/models/summary_model.dart';
import '../../../summarizer/presentation/providers/summary_provider.dart';

const String kSummaryPreferenceKey = 'settings_summary_preference';
const String kNotificationPreferenceKey = 'settings_notifications_enabled';

final notificationPreferenceProvider =
    StateNotifierProvider<NotificationPreferenceNotifier, bool>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return NotificationPreferenceNotifier(storage);
});

class NotificationPreferenceNotifier extends StateNotifier<bool> {
  final StorageService _storage;

  NotificationPreferenceNotifier(this._storage)
      : super(_storage.getBool(kNotificationPreferenceKey) ?? true);

  void toggle() {
    setNotifications(!state);
  }

  void setNotifications(bool enabled) {
    state = enabled;
    _storage.setBool(kNotificationPreferenceKey, enabled);
  }
}

final summaryPreferenceProvider =
    StateNotifierProvider<SummaryPreferenceNotifier, SummaryLength>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return SummaryPreferenceNotifier(storage, ref);
});

class SummaryPreferenceNotifier extends StateNotifier<SummaryLength> {
  final StorageService _storage;
  final Ref _ref;

  SummaryPreferenceNotifier(this._storage, this._ref)
      : super(_loadInitialLength(_storage, _ref));

  static SummaryLength _loadInitialLength(StorageService storage, Ref ref) {
    final saved = storage.getString(kSummaryPreferenceKey);
    SummaryLength length = SummaryLength.medium;
    if (saved == 'Concise (Short bullets)' || saved == 'short') {
      length = SummaryLength.short;
    } else if (saved == 'Detailed (Deep dive)' || saved == 'long') {
      length = SummaryLength.long;
    } else {
      length = SummaryLength.medium;
    }
    return length;
  }

  void setSummaryLength(SummaryLength length) {
    state = length;
    _ref.read(selectedSummaryLengthProvider.notifier).state = length;
    final String stringValue;
    switch (length) {
      case SummaryLength.short:
        stringValue = 'Concise (Short bullets)';
        break;
      case SummaryLength.medium:
        stringValue = 'Balanced (Medium depth)';
        break;
      case SummaryLength.long:
        stringValue = 'Detailed (Deep dive)';
        break;
    }
    _storage.setString(kSummaryPreferenceKey, stringValue);
  }

  String get label {
    switch (state) {
      case SummaryLength.short:
        return 'Concise (Short bullets)';
      case SummaryLength.medium:
        return 'Balanced (Medium depth)';
      case SummaryLength.long:
        return 'Detailed (Deep dive)';
    }
  }
}
