/// Local row sync state for orders and other entities.
enum EntitySyncStatus {
  pending(0),
  syncing(1),
  synced(2),
  failed(3);

  const EntitySyncStatus(this.dbValue);
  final int dbValue;

  static EntitySyncStatus fromDb(int? value) {
    return EntitySyncStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => EntitySyncStatus.pending,
    );
  }
}

/// Outbox row lifecycle in [sync_queue].
enum SyncQueueStatus {
  pending(0),
  processing(1),
  completed(2),
  failed(3);

  const SyncQueueStatus(this.dbValue);
  final int dbValue;

  static SyncQueueStatus fromDb(int? value) {
    return SyncQueueStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SyncQueueStatus.pending,
    );
  }
}

enum SyncEntityType {
  order('order'),
  menuUpdate('menu_update');

  const SyncEntityType(this.dbValue);
  final String dbValue;

  static SyncEntityType fromDb(String? value) {
    return SyncEntityType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SyncEntityType.order,
    );
  }
}

enum SyncOperation {
  create('create'),
  update('update'),
  delete('delete');

  const SyncOperation(this.dbValue);
  final String dbValue;

  static SyncOperation fromDb(String? value) {
    return SyncOperation.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SyncOperation.create,
    );
  }
}
