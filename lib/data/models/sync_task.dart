class SyncTask {
  final int? queueId;
  final String entityType; // orchid | image | care_log
  final String entityId;
  final String action; // UPSERT | DELETE | UPLOAD_IMAGE
  final int retryCount;
  final String? lastError;
  final String createdAt;

  const SyncTask({
    this.queueId,
    required this.entityType,
    required this.entityId,
    required this.action,
    this.retryCount = 0,
    this.lastError,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      if (queueId != null) 'queue_id': queueId,
      'entity_type': entityType,
      'entity_id': entityId,
      'action': action,
      'retry_count': retryCount,
      'last_error': lastError,
      'created_at': createdAt,
    };
  }

  factory SyncTask.fromMap(Map<String, dynamic> map) {
    return SyncTask(
      queueId: map['queue_id'] as int?,
      entityType: (map['entity_type'] ?? '').toString(),
      entityId: (map['entity_id'] ?? '').toString(),
      action: (map['action'] ?? '').toString(),
      retryCount: (map['retry_count'] as int?) ?? 0,
      lastError: map['last_error']?.toString(),
      createdAt: (map['created_at'] ?? '').toString(),
    );
  }
}
