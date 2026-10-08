import '../../domain/entities/dashboard_entities.dart';

class DashboardDataModel extends DashboardData {
  const DashboardDataModel({
    required super.userName,
    required super.userEmail,
    super.avatarUrl,
    required super.quickActions,
    required super.overviewMetrics,
    required super.recentDocuments,
    required super.upcomingSessions,
  });
}
