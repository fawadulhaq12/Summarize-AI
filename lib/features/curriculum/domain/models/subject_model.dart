import 'package:flutter/material.dart';

class SubjectModel {
  final String id;
  final String name;
  final String description;
  final int colorValue;
  final int documentCount;
  final int progressPercentage;
  final DateTime createdAt;

  const SubjectModel({
    required this.id,
    required this.name,
    this.description = '',
    this.colorValue = 0xFF3B82F6,
    this.documentCount = 0,
    this.progressPercentage = 0,
    required this.createdAt,
  });

  Color get color => Color(colorValue);

  SubjectModel copyWith({
    String? id,
    String? name,
    String? description,
    int? colorValue,
    int? documentCount,
    int? progressPercentage,
    DateTime? createdAt,
  }) {
    return SubjectModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      colorValue: colorValue ?? this.colorValue,
      documentCount: documentCount ?? this.documentCount,
      progressPercentage: progressPercentage ?? this.progressPercentage,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
