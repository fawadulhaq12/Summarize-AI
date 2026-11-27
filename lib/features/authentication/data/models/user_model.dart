import '../../domain/entities/user_entity.dart';

class UserModel extends UserEntity {
  const UserModel({
    required super.id,
    required super.email,
    required super.fullName,
    super.phone,
    super.avatarUrl,
    super.profileType,
    super.experienceMode,
    super.themeMode,
    super.summaryLength,
    super.notificationsEnabled,
    required super.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    // Support both snake_case (FastAPI) and camelCase
    final rawProfileType = json['profile_type'] ?? json['profileType'];
    ProfileType? parsedProfileType;
    if (rawProfileType != null) {
      parsedProfileType = ProfileType.values.firstWhere(
        (e) => e.name == rawProfileType.toString().toLowerCase(),
        orElse: () => ProfileType.student,
      );
    }

    final rawCreatedAt = json['created_at'] ?? json['createdAt'];
    DateTime parsedCreatedAt;
    if (rawCreatedAt is String && rawCreatedAt.isNotEmpty) {
      parsedCreatedAt = DateTime.tryParse(rawCreatedAt) ?? DateTime.now();
    } else {
      parsedCreatedAt = DateTime.now();
    }

    return UserModel(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      fullName: (json['full_name'] ?? json['fullName'] ?? '').toString(),
      phone: json['phone']?.toString(),
      avatarUrl: json['avatar_url']?.toString() ?? json['avatarUrl']?.toString(),
      profileType: parsedProfileType,
      experienceMode: json['experience_mode']?.toString() ?? json['experienceMode']?.toString(),
      themeMode: json['theme_mode']?.toString() ?? json['themeMode']?.toString(),
      summaryLength: json['summary_length']?.toString() ?? json['summaryLength']?.toString(),
      notificationsEnabled: json['notifications_enabled'] as bool? ??
          json['notificationsEnabled'] as bool?,
      createdAt: parsedCreatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'full_name': fullName,
      'fullName': fullName,
      'phone': phone,
      'avatar_url': avatarUrl,
      'avatarUrl': avatarUrl,
      'profile_type': profileType?.name,
      'profileType': profileType?.name,
      'experience_mode': experienceMode,
      'theme_mode': themeMode,
      'summary_length': summaryLength,
      'notifications_enabled': notificationsEnabled,
      'created_at': createdAt.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phone,
    String? avatarUrl,
    ProfileType? profileType,
    String? experienceMode,
    String? themeMode,
    String? summaryLength,
    bool? notificationsEnabled,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      profileType: profileType ?? this.profileType,
      experienceMode: experienceMode ?? this.experienceMode,
      themeMode: themeMode ?? this.themeMode,
      summaryLength: summaryLength ?? this.summaryLength,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory UserModel.fromEntity(UserEntity entity) {
    return UserModel(
      id: entity.id,
      email: entity.email,
      fullName: entity.fullName,
      phone: entity.phone,
      avatarUrl: entity.avatarUrl,
      profileType: entity.profileType,
      experienceMode: entity.experienceMode,
      themeMode: entity.themeMode,
      summaryLength: entity.summaryLength,
      notificationsEnabled: entity.notificationsEnabled,
      createdAt: entity.createdAt,
    );
  }
}
