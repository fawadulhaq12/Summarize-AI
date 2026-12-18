import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../data/repositories/api_smart_recall_repository.dart';
import '../../domain/models/notification_preference_model.dart';
import '../../domain/models/recall_item_model.dart';
import '../../domain/repositories/smart_recall_repository.dart';

final smartRecallRepositoryProvider = Provider<SmartRecallRepository>((ref) {
  final owner = ref.watch(authNotifierProvider.select((auth) => auth.valueOrNull?.id));
  return ApiSmartRecallRepository(ref.watch(dioClientProvider), ref.watch(storageServiceProvider), owner);
});

final smartRecallPreferencesProvider =
    AsyncNotifierProvider<
      SmartRecallPreferencesNotifier,
      NotificationPreferenceModel
    >(() {
      return SmartRecallPreferencesNotifier();
    });

class SmartRecallPreferencesNotifier
    extends AsyncNotifier<NotificationPreferenceModel> {
  @override
  Future<NotificationPreferenceModel> build() async {
    final repo = ref.watch(smartRecallRepositoryProvider);
    return repo.getPreferences();
  }

  Future<void> updatePreferences(NotificationPreferenceModel newPrefs) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(smartRecallRepositoryProvider);
      await repo.updatePreferences(newPrefs);
      return newPrefs;
    });
  }

  Future<void> togglePause() async {
    final current = state.value;
    if (current == null) return;
    final updated = current.copyWith(isPaused: !current.isPaused);
    await updatePreferences(updated);
  }
}

final smartRecallDueItemsProvider =
    FutureProvider.family<List<RecallItemModel>, String?>((
      ref,
      subjectId,
    ) async {
      final repo = ref.watch(smartRecallRepositoryProvider);
      return repo.getDueItems(subjectId: subjectId);
    });

final smartRecallWeakConceptsProvider = FutureProvider<List<RecallItemModel>>((
  ref,
) async {
  final repo = ref.watch(smartRecallRepositoryProvider);
  return repo.getWeakConcepts();
});

final smartRecallAllItemsProvider = FutureProvider<List<RecallItemModel>>((
  ref,
) async {
  final repo = ref.watch(smartRecallRepositoryProvider);
  return repo.getAllItems();
});

final smartRecallItemsNotifierProvider =
    AsyncNotifierProvider<SmartRecallItemsNotifier, List<RecallItemModel>>(() {
      return SmartRecallItemsNotifier();
    });

class SmartRecallItemsNotifier extends AsyncNotifier<List<RecallItemModel>> {
  @override
  Future<List<RecallItemModel>> build() async {
    final repo = ref.watch(smartRecallRepositoryProvider);
    return repo.getAllItems();
  }

  Future<void> submitReview({
    required String itemId,
    required RecallRating rating,
  }) async {
    final repo = ref.read(smartRecallRepositoryProvider);
    await repo.submitReview(itemId: itemId, rating: rating);
    ref.invalidateSelf();
    ref.invalidate(smartRecallDueItemsProvider);
    ref.invalidate(smartRecallWeakConceptsProvider);
    ref.invalidate(smartRecallAllItemsProvider);
  }

  Future<void> addItems(List<RecallItemModel> items) async {
    final repo = ref.read(smartRecallRepositoryProvider);
    await repo.addItems(items);
    ref.invalidateSelf();
    ref.invalidate(smartRecallDueItemsProvider);
    ref.invalidate(smartRecallWeakConceptsProvider);
    ref.invalidate(smartRecallAllItemsProvider);
  }
}
