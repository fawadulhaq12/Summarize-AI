import 'package:flutter/material.dart';
import '../../../../app/router/route_paths.dart';
import '../../domain/entities/dashboard_entities.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../models/dashboard_data_model.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  @override
  Future<DashboardData> getDashboardData() async {
    // Realistic simulated network latency
    await Future.delayed(const Duration(milliseconds: 400));

    return DashboardDataModel(
      userName: 'Alex',
      userEmail: 'alex.johnson@example.com',
      avatarUrl:
          'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=150',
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
      overviewMetrics: const [
        OverviewMetricItem(
          id: 'om_study',
          value: '3',
          title: 'Study',
          subtitle: 'Sessions',
          icon: Icons.school_rounded,
          accentColor: Color(0xFF4355F5),
        ),
        OverviewMetricItem(
          id: 'om_tasks',
          value: '5',
          title: 'Tasks',
          subtitle: 'Due/testing',
          icon: Icons.assignment_outlined,
          accentColor: Color(0xFFEF4444),
        ),
        OverviewMetricItem(
          id: 'om_mcqs',
          value: '12',
          title: 'MCQs',
          subtitle: 'Completed',
          icon: Icons.quiz_outlined,
          accentColor: Color(0xFF8B5CF6),
        ),
        OverviewMetricItem(
          id: 'om_streak',
          value: '2',
          title: 'Day',
          subtitle: 'Streak 🔥',
          icon: Icons.local_fire_department_rounded,
          accentColor: Color(0xFFF59E0B),
        ),
      ],
      recentDocuments: [
        RecentDocumentItem(
          id: 'doc_1',
          title: 'Machine Learning Notes.pdf',
          fileType: 'pdf',
          pageCount: 12,
          updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
          progress: 0.85,
        ),
        RecentDocumentItem(
          id: 'doc_2',
          title: 'Biology Chapter 5.docx',
          fileType: 'docx',
          pageCount: 8,
          updatedAt: DateTime.now().subtract(const Duration(days: 1)),
          progress: 1.0,
        ),
        RecentDocumentItem(
          id: 'doc_3',
          title: 'AI Research Paper.pdf',
          fileType: 'pdf',
          pageCount: 24,
          updatedAt: DateTime.now().subtract(const Duration(days: 3)),
          progress: 0.60,
        ),
      ],
      upcomingSessions: const [
        UpcomingSessionItem(
          id: 'sess_1',
          title: 'Read Chapter 5',
          time: '10:00 AM',
          category: 'Biology Notes',
        ),
        UpcomingSessionItem(
          id: 'sess_2',
          title: 'Complete 20 MCQs',
          time: '11:30 AM',
          category: 'Study Session',
        ),
        UpcomingSessionItem(
          id: 'sess_3',
          title: 'Prepare Project Report',
          time: '2:00 PM',
          category: 'High Priority',
        ),
      ],
    );
  }

  @override
  Future<void> refresh() async {
    await Future.delayed(const Duration(milliseconds: 300));
  }
}
