import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/offline_sync_operation.dart';

class OfflineSyncState {
  final List<OfflineSyncOperation> queue;
  final bool isSyncing;
  final DateTime? lastSyncTime;

  const OfflineSyncState({
    this.queue = const [],
    this.isSyncing = false,
    this.lastSyncTime,
  });

  int get pendingCount =>
      queue.where((op) => op.status == OfflineSyncStatus.queued).length;

  OfflineSyncState copyWith({
    List<OfflineSyncOperation>? queue,
    bool? isSyncing,
    DateTime? lastSyncTime,
  }) {
    return OfflineSyncState(
      queue: queue ?? this.queue,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
    );
  }
}

class OfflineSyncNotifier extends StateNotifier<OfflineSyncState> {
  OfflineSyncNotifier()
    : super(
        OfflineSyncState(
          lastSyncTime: DateTime.now().subtract(const Duration(minutes: 12)),
        ),
      );

  void queueOperation({
    required OfflineOperationType type,
    required String entityId,
    required Map<String, dynamic> payload,
  }) {
    // Generate deterministic idempotency ID
    final idempotencyId =
        'sync-${type.name}-$entityId-${DateTime.now().millisecondsSinceEpoch}';

    // Prevent duplicate queuing for exact same entity & timestamp
    final exists = state.queue.any((op) => op.id == idempotencyId);
    if (exists) return;

    final operation = OfflineSyncOperation(
      id: idempotencyId,
      type: type,
      entityId: entityId,
      payload: payload,
      timestamp: DateTime.now(),
    );

    state = state.copyWith(queue: [...state.queue, operation]);
  }

  Future<void> syncAll() async {
    if (state.isSyncing || state.pendingCount == 0) return;

    state = state.copyWith(isSyncing: true);

    // Simulate batch sync
    await Future.delayed(const Duration(milliseconds: 900));

    final updatedQueue = state.queue.map((op) {
      if (op.status == OfflineSyncStatus.queued) {
        return op.copyWith(status: OfflineSyncStatus.synced);
      }
      return op;
    }).toList();

    state = state.copyWith(
      queue: updatedQueue,
      isSyncing: false,
      lastSyncTime: DateTime.now(),
    );
  }
}

final offlineSyncNotifierProvider =
    StateNotifierProvider<OfflineSyncNotifier, OfflineSyncState>((ref) {
      return OfflineSyncNotifier();
    });
