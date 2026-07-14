import 'dart:convert';

class LcdDevice {
  int? localId;
  String deviceId;
  String deviceName;
  String referenceKey;
  int refreshIntervalSeconds;
  int processingDurationSeconds;
  int maxConcurrentProcessingOrders;
  List<int> showCategoryIds;
  bool showItemAggregate;
  bool showReadyColumn;
  bool isActive;
  int? pairedAtMs;
  int? lastActiveAtMs;
  int? createdAtMs;

  LcdDevice({
    this.localId,
    required this.deviceId,
    required this.deviceName,
    required this.referenceKey,
    this.refreshIntervalSeconds = 10,
    this.processingDurationSeconds = 300,
    this.maxConcurrentProcessingOrders = 3,
    this.showCategoryIds = const [],
    this.showItemAggregate = true,
    this.showReadyColumn = false,
    this.isActive = true,
    this.pairedAtMs,
    this.lastActiveAtMs,
    this.createdAtMs,
  });

  Map<String, dynamic> toMap() {
    return {
      if (localId != null) 'local_id': localId,
      'device_id': deviceId,
      'device_name': deviceName,
      'reference_key': referenceKey,
      'refresh_interval': refreshIntervalSeconds,
      'processing_duration_seconds': processingDurationSeconds,
      'max_concurrent_processing_orders': maxConcurrentProcessingOrders,
      'show_categories': encodeCategoryIds(showCategoryIds),
      'show_item_aggregate': showItemAggregate ? 1 : 0,
      'show_ready_column': showReadyColumn ? 1 : 0,
      'is_active': isActive ? 1 : 0,
      'paired_at': pairedAtMs,
      'last_active_at': lastActiveAtMs,
      'created_at': createdAtMs ?? DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory LcdDevice.fromMap(Map<String, dynamic> map) {
    return LcdDevice(
      localId: map['local_id'] as int?,
      deviceId: map['device_id'] as String,
      deviceName: (map['device_name'] as String?) ?? 'Kitchen LCD',
      referenceKey: map['reference_key'] as String,
      refreshIntervalSeconds: map['refresh_interval'] as int? ?? 10,
      processingDurationSeconds:
          map['processing_duration_seconds'] as int? ?? 300,
      maxConcurrentProcessingOrders:
          map['max_concurrent_processing_orders'] as int? ?? 3,
      showCategoryIds: parseCategoryIds(map['show_categories'] as String?),
      showItemAggregate: (map['show_item_aggregate'] as int? ?? 1) == 1,
      showReadyColumn: (map['show_ready_column'] as int? ?? 0) == 1,
      isActive: (map['is_active'] as int? ?? 1) == 1,
      pairedAtMs: map['paired_at'] as int?,
      lastActiveAtMs: map['last_active_at'] as int?,
      createdAtMs: map['created_at'] as int?,
    );
  }

  factory LcdDevice.fromApiJson(Map<String, dynamic> json) {
    final columnConfig = json['columnConfig'];
    final showReady = json['showReadyColumn'] == true ||
        (columnConfig is Map && columnConfig['showReady'] == true);

    return LcdDevice(
      deviceId: json['deviceId']?.toString() ?? '',
      deviceName: json['deviceName']?.toString() ?? 'Kitchen LCD',
      referenceKey: (json['referenceKey']?.toString() ?? '').toUpperCase(),
      refreshIntervalSeconds:
          (json['refreshIntervalSeconds'] as num?)?.toInt() ?? 10,
      processingDurationSeconds:
          (json['processingDurationSeconds'] as num?)?.toInt() ?? 300,
      maxConcurrentProcessingOrders:
          (json['maxConcurrentProcessingOrders'] as num?)?.toInt() ?? 3,
      showCategoryIds: const [],
      showItemAggregate: json['showItemAggregate'] != false,
      showReadyColumn: showReady,
      isActive: json['isActive'] != false,
    );
  }

  Map<String, dynamic> toApiCreateJson({
    required List<String> showCategoryServerIds,
  }) =>
      _toApiJson(showCategoryServerIds: showCategoryServerIds);

  Map<String, dynamic> toApiUpdateJson({
    required List<String> showCategoryServerIds,
  }) =>
      _toApiJson(showCategoryServerIds: showCategoryServerIds, includeActive: true);

  Map<String, dynamic> _toApiJson({
    required List<String> showCategoryServerIds,
    bool includeActive = false,
  }) {
    return {
      'deviceName': deviceName,
      'refreshIntervalSeconds': refreshIntervalSeconds,
      'processingDurationSeconds': processingDurationSeconds,
      'maxConcurrentProcessingOrders': maxConcurrentProcessingOrders,
      'showCategoryIds': showCategoryServerIds,
      'showItemAggregate': showItemAggregate,
      'showReadyColumn': showReadyColumn,
      'columnConfig': {
        'showQueued': true,
        'showProcessing': true,
        if (showReadyColumn) 'showReady': true,
      },
      if (includeActive) 'isActive': isActive,
    };
  }

  LcdDevice copyWith({
    int? localId,
    String? deviceId,
    String? deviceName,
    String? referenceKey,
    int? refreshIntervalSeconds,
    int? processingDurationSeconds,
    int? maxConcurrentProcessingOrders,
    List<int>? showCategoryIds,
    bool? showItemAggregate,
    bool? showReadyColumn,
    bool? isActive,
    int? pairedAtMs,
    int? lastActiveAtMs,
    int? createdAtMs,
  }) {
    return LcdDevice(
      localId: localId ?? this.localId,
      deviceId: deviceId ?? this.deviceId,
      deviceName: deviceName ?? this.deviceName,
      referenceKey: referenceKey ?? this.referenceKey,
      refreshIntervalSeconds:
          refreshIntervalSeconds ?? this.refreshIntervalSeconds,
      processingDurationSeconds:
          processingDurationSeconds ?? this.processingDurationSeconds,
      maxConcurrentProcessingOrders: maxConcurrentProcessingOrders ??
          this.maxConcurrentProcessingOrders,
      showCategoryIds: showCategoryIds ?? this.showCategoryIds,
      showItemAggregate: showItemAggregate ?? this.showItemAggregate,
      showReadyColumn: showReadyColumn ?? this.showReadyColumn,
      isActive: isActive ?? this.isActive,
      pairedAtMs: pairedAtMs ?? this.pairedAtMs,
      lastActiveAtMs: lastActiveAtMs ?? this.lastActiveAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  static List<int> parseCategoryIds(String? raw) {
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .map((value) => int.tryParse(value.toString()))
            .whereType<int>()
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static String encodeCategoryIds(List<int> ids) => jsonEncode(ids);
}
