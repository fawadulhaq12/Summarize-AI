enum ProfileType { student, professional }

class UserEntity {
  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final String? avatarUrl;
  final ProfileType? profileType;
  final String? experienceMode;
  final String? themeMode;
  final String? summaryLength;
  final bool? notificationsEnabled;
  final DateTime createdAt;

  const UserEntity({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.avatarUrl,
    this.profileType,
    this.experienceMode,
    this.themeMode,
    this.summaryLength,
    this.notificationsEnabled,
    required this.createdAt,
  });

  bool get hasProfileType => profileType != null;
}
