enum OfflineSyncStatus { queued, syncing, synced, failed }

enum OfflineOperationType {
  quizAttempt,
  flashcardReview,
  summaryView,
  smartRecallRating,
}

class OfflineSyncOperation {
  final String id; // Idempotency key (e.g. attemptId or UUID)
  final OfflineOperationType type;
  final String entityId;
  final Map<String, dynamic> payload;
  final DateTime timestamp;
  final OfflineSyncStatus status;
  final int retryCount;
  final String? errorMessage;

  const OfflineSyncOperation({
    required this.id,
    required this.type,
    required this.entityId,
    required this.payload,
    required this.timestamp,
    this.status = OfflineSyncStatus.queued,
    this.retryCount = 0,
    this.errorMessage,
  });

  OfflineSyncOperation copyWith({
    String? id,
    OfflineOperationType? type,
    String? entityId,
    Map<String, dynamic>? payload,
    DateTime? timestamp,
    OfflineSyncStatus? status,
    int? retryCount,
    String? errorMessage,
  }) {
    return OfflineSyncOperation(
      id: id ?? this.id,
      type: type ?? this.type,
      entityId: entityId ?? this.entityId,
      payload: payload ?? this.payload,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
