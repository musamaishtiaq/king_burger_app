import 'dart:convert';

import 'sync_status.dart';

class SyncQueueItem {
  SyncQueueItem({
    this.id,
    required this.entityType,
    this.entityLocalId,
    required this.operation,
    required this.payload,
    this.priority = 0,
    this.status = SyncQueueStatus.pending,
    this.attempts = 0,
    this.maxAttempts = 3,
    this.lastAttemptAtMs,
    this.errorMessage,
    this.createdAtMs,
  });

  int? id;
  SyncEntityType entityType;
  int? entityLocalId;
  SyncOperation operation;
  Map<String, dynamic> payload;
  int priority;
  SyncQueueStatus status;
  int attempts;
  int maxAttempts;
  int? lastAttemptAtMs;
  String? errorMessage;
  int? createdAtMs;

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'entity_type': entityType.dbValue,
      'entity_local_id': entityLocalId,
      'operation': operation.dbValue,
      'payload': jsonEncode(payload),
      'priority': priority,
      'status': status.dbValue,
      'attempts': attempts,
      'max_attempts': maxAttempts,
      'last_attempt_at': lastAttemptAtMs,
      'error_message': errorMessage,
      'created_at': createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory SyncQueueItem.fromMap(Map<String, dynamic> map) {
    final rawPayload = map['payload'];
    Map<String, dynamic> payload;
    if (rawPayload is String) {
      payload = jsonDecode(rawPayload) as Map<String, dynamic>;
    } else if (rawPayload is Map<String, dynamic>) {
      payload = rawPayload;
    } else {
      payload = {};
    }

    return SyncQueueItem(
      id: map['id'] as int?,
      entityType: SyncEntityType.fromDb(map['entity_type'] as String?),
      entityLocalId: map['entity_local_id'] as int?,
      operation: SyncOperation.fromDb(map['operation'] as String?),
      payload: payload,
      priority: (map['priority'] as num?)?.toInt() ?? 0,
      status: SyncQueueStatus.fromDb(map['status'] as int?),
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      maxAttempts: (map['max_attempts'] as num?)?.toInt() ?? 3,
      lastAttemptAtMs: map['last_attempt_at'] as int?,
      errorMessage: map['error_message'] as String?,
      createdAtMs: map['created_at'] as int?,
    );
  }

  SyncQueueItem copyWith({
    int? id,
    SyncQueueStatus? status,
    int? attempts,
    int? lastAttemptAtMs,
    String? errorMessage,
  }) {
    return SyncQueueItem(
      id: id ?? this.id,
      entityType: entityType,
      entityLocalId: entityLocalId,
      operation: operation,
      payload: payload,
      priority: priority,
      status: status ?? this.status,
      attempts: attempts ?? this.attempts,
      maxAttempts: maxAttempts,
      lastAttemptAtMs: lastAttemptAtMs ?? this.lastAttemptAtMs,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAtMs: createdAtMs,
    );
  }
}
