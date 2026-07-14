import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:signalr_netcore/hub_connection.dart';
import 'package:signalr_netcore/hub_connection_builder.dart';
import 'package:signalr_netcore/http_connection_options.dart';

import '../config/api_config.dart';
import '../models/device/app_mode.dart';
import '../models/order/order_status.dart';
import '../models/realtime/hub_events.dart';
import 'app_mode_service.dart';
import 'auth_session_service.dart';
import 'menu_sync_service.dart';
import 'order_lifecycle_service.dart';
import 'order_realtime_service.dart';
import 'sync_manager.dart';

/// Connects to `/hubs/shop` and fans out live refresh signals to UI layers.
class ShopHubService extends ChangeNotifier {
  ShopHubService._();

  static final ShopHubService instance = ShopHubService._();

  HubConnection? _connection;
  bool _starting = false;
  bool _started = false;
  HubConnectionState _connectionState = HubConnectionState.Disconnected;
  String? _lastError;

  int _boardRefreshTick = 0;
  int _readyOrdersRefreshTick = 0;
  int _devicesRefreshTick = 0;

  bool get isConnected => _connectionState == HubConnectionState.Connected;
  HubConnectionState get connectionState => _connectionState;
  String? get lastError => _lastError;
  int get boardRefreshTick => _boardRefreshTick;
  int get readyOrdersRefreshTick => _readyOrdersRefreshTick;
  int get devicesRefreshTick => _devicesRefreshTick;

  bool get canConnect => SyncManager.instance.canSync;

  void start() {
    if (!canConnect || _started) return;
    _started = true;
    unawaited(_connect());
  }

  void stop() {
    _started = false;
    unawaited(_disconnect());
  }

  Future<void> reconnectIfNeeded() async {
    if (!canConnect) {
      stop();
      return;
    }
    if (!_started) {
      start();
      return;
    }
    if (!isConnected) {
      await _connect();
    }
  }

  Future<void> _connect() async {
    if (!canConnect || _starting) return;

    final shopId = AuthSessionService.instance.shopId;
    final token = AuthSessionService.instance.bearerToken;
    if (shopId == null || shopId.isEmpty || token == null || token.isEmpty) {
      return;
    }

    _starting = true;
    _lastError = null;
    notifyListeners();

    try {
      await _disconnect(notify: false);

      final hubUrl = ApiConfig.signalRHubUrl;
      final connection = HubConnectionBuilder()
          .withUrl(
            hubUrl,
            options: HttpConnectionOptions(
              accessTokenFactory: () async =>
                  AuthSessionService.instance.bearerToken ?? '',
            ),
          )
          .withAutomaticReconnect()
          .build();

      connection.onclose(({error}) {
        _connectionState = HubConnectionState.Disconnected;
        if (error != null) {
          _lastError = error.toString();
        }
        notifyListeners();
      });

      connection.onreconnected(({connectionId}) {
        _connectionState = HubConnectionState.Connected;
        unawaited(_joinShopGroup(shopId));
        notifyListeners();
      });

      connection.onreconnecting(({error}) {
        _connectionState = HubConnectionState.Reconnecting;
        if (error != null) {
          _lastError = error.toString();
        }
        notifyListeners();
      });

      _registerHandlers(connection, shopId);

      await connection.start();
      _connectionState = connection.state ?? HubConnectionState.Connected;
      _connection = connection;
      await _joinShopGroup(shopId);
    } catch (e) {
      _lastError = e.toString();
      _connectionState = HubConnectionState.Disconnected;
    } finally {
      _starting = false;
      notifyListeners();
    }
  }

  Future<void> _disconnect({bool notify = true}) async {
    final connection = _connection;
    _connection = null;
    if (connection != null) {
      try {
        await connection.stop();
      } catch (_) {}
    }
    _connectionState = HubConnectionState.Disconnected;
    if (notify) notifyListeners();
  }

  Future<void> _joinShopGroup(String shopId) async {
    final connection = _connection;
    if (connection == null || !isConnected) return;
    try {
      await connection.invoke('JoinShopGroup', args: [shopId]);
    } catch (e) {
      _lastError = e.toString();
    }
  }

  void _registerHandlers(HubConnection connection, String shopId) {
    connection.on('MenuUpdated', (args) {
      unawaited(_onMenuUpdated(args, shopId));
    });
    connection.on('OrderCreated', (args) {
      unawaited(_onOrderCreated(args));
    });
    connection.on('OrderStatusChanged', (args) {
      unawaited(_onOrderStatusChanged(args));
    });
    connection.on('LCDConfigUpdated', (args) {
      unawaited(_onLcdConfigUpdated(args, shopId));
    });
    connection.on('DevicePaired', (args) {
      _onDevicePaired(args);
    });
    connection.on('DeviceUnpaired', (args) {
      _onDeviceUnpaired(args);
    });
  }

  Future<void> _onMenuUpdated(List<Object?>? args, String shopId) async {
    final map = HubEventParser.mapFromArgs(args);
    if (map == null) return;
    final event = MenuUpdatedEvent.fromJson(map);
    if (event.shopId.isNotEmpty && event.shopId != shopId) return;

    try {
      await MenuSyncService.instance.pullMenuIfStale(force: true);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _onOrderCreated(List<Object?>? args) async {
    final map = HubEventParser.mapFromArgs(args);
    if (map == null) return;

    try {
      final event = OrderCreatedEvent.fromJson(map);
      final inserted =
          await OrderRealtimeService.instance.applyOrderCreated(event);
      if (inserted) {
        await OrderLifecycleService.instance.onOrderCreated(0);
      }
      _bumpBoardRefresh();
      if (_isReadyRelevant(event.status)) {
        _bumpReadyOrdersRefresh();
      }
    } catch (e) {
      _lastError = e.toString();
      _bumpBoardRefresh();
    }
  }

  Future<void> _onOrderStatusChanged(List<Object?>? args) async {
    final map = HubEventParser.mapFromArgs(args);
    if (map == null) return;

    try {
      final event = OrderStatusChangedEvent.fromJson(map);
      await OrderRealtimeService.instance.applyOrderStatusChanged(event);
      _bumpBoardRefresh();
      if (_isReadyRelevant(event.status)) {
        _bumpReadyOrdersRefresh();
      }
    } catch (e) {
      _lastError = e.toString();
      _bumpBoardRefresh();
    }
  }

  Future<void> _onLcdConfigUpdated(
    List<Object?>? args,
    String shopId,
  ) async {
    final map = HubEventParser.mapFromArgs(args);
    if (map == null) return;

    final event = LcdConfigUpdatedEvent.fromJson(map);
    if (event.shopId.isNotEmpty && event.shopId != shopId) return;

    final mode = AppModeService.instance.appMode;
    if (mode != AppMode.display) return;

    final pairedId = AppModeService.instance.pairedLcdServerDeviceId;
    if (pairedId == null || pairedId.isEmpty) return;
    if (event.lcdDeviceId.isNotEmpty && event.lcdDeviceId != pairedId) return;

    _bumpBoardRefresh();
  }

  void _onDevicePaired(List<Object?>? args) {
    final map = HubEventParser.mapFromArgs(args);
    if (map == null) return;
    DevicePairedEvent.fromJson(map);
    _devicesRefreshTick++;
    notifyListeners();
  }

  void _onDeviceUnpaired(List<Object?>? args) {
    final map = HubEventParser.mapFromArgs(args);
    if (map == null) return;
    DeviceUnpairedEvent.fromJson(map);
    _devicesRefreshTick++;
    notifyListeners();
  }

  void _bumpBoardRefresh() {
    _boardRefreshTick++;
    notifyListeners();
  }

  void _bumpReadyOrdersRefresh() {
    _readyOrdersRefreshTick++;
    notifyListeners();
  }

  bool _isReadyRelevant(OrderStatus status) {
    return status == OrderStatus.ready || status == OrderStatus.completed;
  }
}
