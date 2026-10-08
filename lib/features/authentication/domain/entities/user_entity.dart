enum ProfileType { student, professional }

class UserEntity {
  final String id;
  final String email;
  final String fullName;
  final String? avatarUrl;
  final ProfileType? profileType;
  final DateTime createdAt;

  const UserEntity({
    required this.id,
    required this.email,
    required this.fullName,
    this.avatarUrl,
    this.profileType,
    required this.createdAt,
  });

  bool get hasProfileType => profileType != null;
}
