import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../domain/entities/dashboard_entities.dart';

final dashboardDataProvider =
    AsyncNotifierProvider<DashboardNotifier, DashboardData>(() {
      return DashboardNotifier();
    });

class DashboardNotifier extends AsyncNotifier<DashboardData> {
  @override
  Future<DashboardData> build() async {
    final repo = ref.watch(dashboardRepositoryProvider);
    return await repo.getDashboardData();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(dashboardRepositoryProvider);
      return await repo.getDashboardData();
    });
  }
}

final dashboardSearchQueryProvider = StateProvider<String>((ref) => '');
