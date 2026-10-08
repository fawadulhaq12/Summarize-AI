import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/dashboard/data/repositories/dashboard_repository_impl.dart';

void main() {
  late DashboardRepositoryImpl repo;

  setUp(() {
    repo = DashboardRepositoryImpl();
  });

  test('Loads dashboard data successfully with required mock items', () async {
    final data = await repo.getDashboardData();

    expect(data.userName, 'Alex');
    expect(data.quickActions.length, 4);
    expect(data.overviewMetrics.length, 4);
    expect(data.recentDocuments.length, greaterThanOrEqualTo(2));
    expect(data.upcomingSessions.length, greaterThanOrEqualTo(2));
  });
}
