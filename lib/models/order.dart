import 'package:intl/intl.dart';

import 'order/order_status.dart';
import 'sync/sync_status.dart';

class Order {
  int? id;
  String orderNumber;
  String customerDetails;
  String dateTime;
  int? dateTimeEpoch;
  double totalPrice;
  bool isProcessed;
  bool isCashOnDelivery;
  OrderStatus status;
  int? processingStartedAtMs;
  int? processingEndsAtMs;
  int? readyAtMs;
  String? serverId;
  String? clientRequestId;
  EntitySyncStatus syncStatus;
  int syncAttempts;
  int? lastSyncAttemptMs;

  static final DateFormat _storedDisplayFormat =
      DateFormat('yyyy-MM-dd hh:mm:ss a', 'en_US');

  static String formatStoredDateTime(DateTime dt) =>
      _storedDisplayFormat.format(dt);

  static DateTime? parseStoredDateTime(String? raw) {
    if (raw == null) return null;
    final s = raw.trim();
    if (s.isEmpty) return null;
    try {
      return DateTime.parse(s);
    } catch (_) {}
    try {
      return _storedDisplayFormat.parse(s);
    } catch (_) {}
    return null;
  }

  /// Receipt header: strip mobile letter prefix and leading zeros (A_0001 → 1).
  static String slipDisplayNumber(String orderNumber) {
    final raw = orderNumber.trim();
    if (raw.isEmpty) return raw;

    String digitsPart;
    final underscore = raw.indexOf('_');
    if (underscore >= 0 && underscore < raw.length - 1) {
      digitsPart = raw.substring(underscore + 1);
    } else {
      final match = RegExp(r'^[A-Za-z](\d+)$').firstMatch(raw);
      if (match != null) {
        digitsPart = match.group(1)!;
      } else {
        digitsPart = raw.replaceAll(RegExp(r'^[A-Za-z]+'), '');
        if (digitsPart.isEmpty) return raw;
      }
    }

    final n = int.tryParse(digitsPart);
    return n != null ? n.toString() : digitsPart;
  }

  Order({
    this.id,
    required this.orderNumber,
    required this.customerDetails,
    required this.dateTime,
    this.dateTimeEpoch,
    required this.totalPrice,
    this.isProcessed = false,
    this.isCashOnDelivery = false,
    OrderStatus? status,
    this.processingStartedAtMs,
    this.processingEndsAtMs,
    this.readyAtMs,
    this.serverId,
    this.clientRequestId,
    this.syncStatus = EntitySyncStatus.synced,
    this.syncAttempts = 0,
    this.lastSyncAttemptMs,
  }) : status = status ??
            (isProcessed ? OrderStatus.completed : OrderStatus.queued);

  Map<String, dynamic> toMap() {
    final processed = status == OrderStatus.completed;
    return {
      'id': id,
      'orderNumber': orderNumber,
      'customerDetails': customerDetails,
      'dateTime': dateTime,
      'dateTimeEpoch': dateTimeEpoch,
      'totalPrice': totalPrice,
      'isProcessed': processed ? 1 : 0,
      'isCashOnDelivery': isCashOnDelivery ? 1 : 0,
      'status': status.dbValue,
      'processing_started_at': processingStartedAtMs,
      'processing_ends_at': processingEndsAtMs,
      'ready_at': readyAtMs,
      'server_id': serverId,
      'client_request_id': clientRequestId,
      'sync_status': syncStatus.dbValue,
      'sync_attempts': syncAttempts,
      'last_sync_attempt': lastSyncAttemptMs,
    };
  }

  factory Order.fromMap(Map<String, dynamic> map) {
    final processed = map['isProcessed'] == 1;
    final status = map['status'] != null
        ? OrderStatus.fromDb(map['status'] as String?)
        : (processed ? OrderStatus.completed : OrderStatus.queued);

    return Order(
      id: map['id'],
      orderNumber: map['orderNumber'],
      customerDetails: map['customerDetails'],
      dateTime: map['dateTime'],
      dateTimeEpoch: map['dateTimeEpoch'] as int?,
      totalPrice: map['totalPrice'],
      isProcessed: status == OrderStatus.completed,
      isCashOnDelivery: map['isCashOnDelivery'] == 1,
      status: status,
      processingStartedAtMs: map['processing_started_at'] as int?,
      processingEndsAtMs: map['processing_ends_at'] as int?,
      readyAtMs: map['ready_at'] as int?,
      serverId: map['server_id'] as String?,
      clientRequestId: map['client_request_id'] as String?,
      syncStatus: EntitySyncStatus.fromDb(map['sync_status'] as int?),
      syncAttempts: (map['sync_attempts'] as num?)?.toInt() ?? 0,
      lastSyncAttemptMs: map['last_sync_attempt'] as int?,
    );
  }

  Duration? get processingTimeRemaining {
    final endsAt = processingEndsAtMs;
    if (endsAt == null || status != OrderStatus.processing) return null;
    final remainingMs = endsAt - DateTime.now().millisecondsSinceEpoch;
    if (remainingMs <= 0) return Duration.zero;
    return Duration(milliseconds: remainingMs);
  }
}
