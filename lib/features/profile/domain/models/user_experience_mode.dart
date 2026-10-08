import 'package:flutter/material.dart';

enum UserExperienceMode {
  study(
    'Study Mode',
    Icons.school_rounded,
    'Academic learning, revision, MCQs, and concepts',
  ),
  work(
    'Work Mode',
    Icons.business_center_rounded,
    'Productivity, action items, tasks, and reports',
  );

  final String label;
  final IconData icon;
  final String description;

  const UserExperienceMode(this.label, this.icon, this.description);

  bool get isStudy => this == UserExperienceMode.study;
  bool get isWork => this == UserExperienceMode.work;
  String get title => label;
  String get subtitle => description;
}
