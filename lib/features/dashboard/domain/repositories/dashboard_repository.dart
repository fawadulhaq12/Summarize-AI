import '../entities/dashboard_entities.dart';

abstract class DashboardRepository {
  Future<DashboardData> getDashboardData();
  Future<void> refresh();
}
