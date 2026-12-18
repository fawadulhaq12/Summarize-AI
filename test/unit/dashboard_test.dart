import 'package:flutter_test/flutter_test.dart';
import 'package:summarizeai/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:summarizeai/features/authentication/domain/entities/user_entity.dart';

void main() {
  late DashboardRepositoryImpl repo;

  setUp(() {
    repo = DashboardRepositoryImpl(user: UserEntity(id: 'test-user', email: 'test@example.com', fullName: 'Test Student', createdAt: DateTime(2025)));
  });

  test('Uses the authenticated user and does not fabricate learning activity', () async {
    final data = await repo.getDashboardData();

    expect(data.userName, 'Test Student');
    expect(data.userEmail, 'test@example.com');
    expect(data.quickActions.length, 4);
    expect(data.overviewMetrics, isEmpty);
    expect(data.recentDocuments, isEmpty);
    expect(data.upcomingSessions, isEmpty);
  });
}
