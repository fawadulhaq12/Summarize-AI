import 'package:flutter/material.dart';

class QuickActionItem {
  final String id;
  final String title;
  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final String route;

  const QuickActionItem({
    required this.id,
    required this.title,
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.route,
  });
}

class OverviewMetricItem {
  final String id;
  final String value;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;

  const OverviewMetricItem({
    required this.id,
    required this.value,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
  });
}

class RecentDocumentItem {
  final String id;
  final String title;
  final String fileType; // pdf, docx, txt
  final int pageCount;
  final DateTime updatedAt;
  final double progress; // 0.0 to 1.0

  const RecentDocumentItem({
    required this.id,
    required this.title,
    required this.fileType,
    required this.pageCount,
    required this.updatedAt,
    this.progress = 1.0,
  });
}

class UpcomingSessionItem {
  final String id;
  final String title;
  final String time;
  final String category;
  final bool isCompleted;

  const UpcomingSessionItem({
    required this.id,
    required this.title,
    required this.time,
    required this.category,
    this.isCompleted = false,
  });
}

class DashboardData {
  final String userName;
  final String userEmail;
  final String? avatarUrl;
  final List<QuickActionItem> quickActions;
  final List<OverviewMetricItem> overviewMetrics;
  final List<RecentDocumentItem> recentDocuments;
  final List<UpcomingSessionItem> upcomingSessions;

  const DashboardData({
    required this.userName,
    required this.userEmail,
    this.avatarUrl,
    required this.quickActions,
    required this.overviewMetrics,
    required this.recentDocuments,
    required this.upcomingSessions,
  });
}
