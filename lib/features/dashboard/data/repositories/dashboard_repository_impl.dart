import 'package:flutter/material.dart';
import '../../../../app/router/route_paths.dart';
import '../../domain/entities/dashboard_entities.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../models/dashboard_data_model.dart';
import '../../../authentication/domain/entities/user_entity.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  DashboardRepositoryImpl({this.user});
  final UserEntity? user;

  @override
  Future<DashboardData> getDashboardData() async {
    return DashboardDataModel(
      userName: user?.fullName ?? '',
      userEmail: user?.email ?? '',
      avatarUrl: user?.avatarUrl,
      quickActions: const [
        QuickActionItem(
          id: 'qa_upload',
          title: 'Upload\nDocument',
          icon: Icons.upload_file_rounded,
          color: Color(0xFF4355F5),
          backgroundColor: Color(0xFFEEF2FF),
          route: RoutePaths.documents,
        ),
        QuickActionItem(
          id: 'qa_ai_chat',
          title: 'AI Chat\nAssistant',
          icon: Icons.auto_awesome_rounded,
          color: Color(0xFF0284C7),
          backgroundColor: Color(0xFFE0F2FE),
          route: RoutePaths.study,
        ),
        QuickActionItem(
          id: 'qa_study_plan',
          title: 'Study\nPlan',
          icon: Icons.calendar_today_rounded,
          color: Color(0xFFD97706),
          backgroundColor: Color(0xFFFEF3C7),
          route: RoutePaths.study,
        ),
        QuickActionItem(
          id: 'qa_new_task',
          title: 'New\nTask',
          icon: Icons.check_circle_outline_rounded,
          color: Color(0xFF16A34A),
          backgroundColor: Color(0xFFDCFCE7),
          route: RoutePaths.tasks,
        ),
      ],
      overviewMetrics: const [],
      recentDocuments: const [],
      upcomingSessions: const [],
    );
  }

  @override
  Future<void> refresh() async {}
}
