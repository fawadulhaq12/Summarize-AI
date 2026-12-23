enum NotificationType { study, task, system, document }

enum NotificationFilter { all, unread, study, tasks, system }

class NotificationEntity {
  final String id;
  final String title;
  final String message;
  final NotificationType type;
  final DateTime timestamp;
  final bool isRead;
  final String? actionRoute;
  final String? studyStatus;
  final String? studyMode;
  final String? documentId;
  final String? documentName;

  bool get isUnread => !isRead && !timestamp.isAfter(DateTime.now());

  const NotificationEntity({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.timestamp,
    this.isRead = false,
    this.actionRoute,
    this.studyStatus,
    this.studyMode,
    this.documentId,
    this.documentName,
  });

  NotificationEntity copyWith({
    String? id,
    String? title,
    String? message,
    NotificationType? type,
    DateTime? timestamp,
    bool? isRead,
    String? actionRoute,
  }) {
    return NotificationEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      actionRoute: actionRoute ?? this.actionRoute,
      studyStatus: studyStatus,
      studyMode: studyMode,
      documentId: documentId,
      documentName: documentName,
    );
  }
}
