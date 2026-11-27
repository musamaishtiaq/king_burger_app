import 'package:flutter/foundation.dart' show ChangeNotifier, debugPrint;
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_exception.dart';
import '../api/api_client.dart';
import '../api/endpoints/menu_api.dart';
import '../api/endpoints/shops_api.dart';
import '../models/category.dart';
import '../models/device/app_mode.dart';
import '../models/menu/menu_snapshot.dart';
import '../models/product.dart';
import '../widgets/dbHelper.dart';
import 'app_mode_service.dart';
import 'auth_session_service.dart';
import 'paired_device_session_service.dart';
import 'sync_manager.dart';

/// Whether local seed menu should upload after login.
/// Version alone is unreliable — some APIs start at 1 with an empty menu.
bool shouldSeedLocalMenuToServer({
  required int menuVersion,
  required int categoryCount,
  required int productCount,
}) {
  if (menuVersion == 0) return true;
  return categoryCount == 0 && productCount == 0;
}

/// Whether a failed menu GET should be retried (per api_flutter_integration_guide.md §5.2).
bool isRetryableMenuPullError(Object error) {
  if (error is ApiException) {
    if (error.isMenuLoadFailed) return true;
    final status = error.statusCode;
    if (status == 401 || status == 403 || status == 404) return false;
    if (status == 502 || status == 503 || status == 504) return true;
    if (status == 408 || status == 429) return true;
    if (status != null && status >= 500) return true;
    if (_looksLikeTransientServerFailure(error.message)) return true;
    return false;
  }
  if (_looksLikeTransientServerFailure(error.toString())) return true;
  return true;
}

bool _looksLikeTransientServerFailure(String message) {
  final lower = message.toLowerCase();
  return lower.contains('transient failure') ||
      lower.contains('transient error');
}

/// User-facing text for menu pull failures — branch on error.code, not raw server text.
String formatMenuPullErrorMessage(Object error) {
  if (error is ApiException) {
    if (error.code == 'REQUEST_TIMEOUT' || error.statusCode == 408) {
      return 'Menu request timed out. Please try again.';
    }
    if (error.isMenuLoadFailed) {
      return error.message.isNotEmpty
          ? error.message
          : 'Could not load menu. Please try again.';
    }
    if (error.isForbidden) {
      return 'You do not have access to this shop menu.';
    }
    if (error.isUnauthorized || error.isDeviceRevoked) {
      return 'Session expired. Please sign in or pair this device again.';
    }
    if (error.message.isNotEmpty && !_looksLikeTransientServerFailure(error.message)) {
      return error.message;
    }
  }
  final raw = error.toString();
  if (_looksLikeTransientServerFailure(raw)) {
    return 'Could not load menu. Please try again.';
  }
  return 'Menu sync failed. Check your connection and try again.';
}

/// Backoff for GET /menu retries: 1s → 2s → 4s … capped at 8s.
int menuPullRetryDelayMs(int attempt) {
  const baseMs = 1000;
  const capMs = 8000;
  final delay = baseMs * (1 << (attempt - 1));
  return delay > capMs ? capMs : delay;
}

/// Backoff for GET /menu/version probes: 500ms → 1s → 2s.
int menuVersionProbeDelayMs(int probeIndex) {
  const delays = [500, 1000, 2000];
  if (probeIndex < 0) return delays.first;
  if (probeIndex >= delays.length) return delays.last;
  return delays[probeIndex];
}

enum MenuPullOutcome { success, skipped, failed }

class MenuPullResult {
  const MenuPullResult({
    required this.outcome,
    this.errorMessage,
    this.attempts = 0,
  });

  final MenuPullOutcome outcome;
  final String? errorMessage;
  final int attempts;

  bool get success => outcome == MenuPullOutcome.success;
}

/// Pulls menu from API into local SQLite and supports Primary menu writes.
class MenuSyncService extends ChangeNotifier {
  MenuSyncService._();

  static final MenuSyncService instance = MenuSyncService._();

  final DbHelper _db = DbHelper();
  final MenuApi _menuApi = MenuApi(ApiClient.instance);
  final ShopsApi _shopsApi = ShopsApi(ApiClient.instance);

  static const _menuPullMaxAttempts = 3;
  /// Keep post-pair retries short so Secondary UI does not sit on a spinner.
  static const _pairedMenuPullMaxAttempts = 3;
  static const _menuVersionProbeMaxAttempts = 2;
  static const _pairedMenuSettleDelay = Duration(milliseconds: 300);

  String? _lastPullError;
  bool _isPulling = false;
  Future<MenuPullResult>? _inFlightPull;

  String? get lastPullError => _lastPullError;
  bool get isPulling => _isPulling;

  static String _menuVersionKey(String shopId) => 'api_menu_version_$shopId';

  /// Primary owner menu sync runs after login; API enforces subscription on writes.
  /// Secondary/Display still require an active cloud subscription.
  bool get canSyncMenu {
    if (!AuthSessionService.instance.isAuthenticated) return false;
    final shopId = AuthSessionService.instance.shopId;
    if (shopId == null || shopId.isEmpty) return false;

    final isPrimaryOwner = AppModeService.instance.appMode == AppMode.primary &&
        AuthSessionService.instance.activeKind != AuthTokenKind.device;
    if (isPrimaryOwner) return true;

    if (hasPairedDeviceCloudSession(
      appMode: AppModeService.instance.appMode,
      hasDeviceSession: AuthSessionService.instance.hasDeviceSession,
      activeTokenKind: AuthSessionService.instance.activeKind,
    )) {
      return true;
    }

    return SyncManager.instance.canSync;
  }

  bool get canPullMenu => canSyncMenu;

  bool get canWriteMenu {
    if (!canSyncMenu) return false;
    if (AppModeService.instance.appMode != AppMode.primary) return false;
    return AuthSessionService.instance.activeKind != AuthTokenKind.device;
  }

  Future<int?> getCachedMenuVersion(String shopId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_menuVersionKey(shopId));
  }

  Future<void> _saveMenuVersion(String shopId, int version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_menuVersionKey(shopId), version);
  }

  /// After Primary auth: upload free-tier local menu when server is empty, then pull.
  Future<void> syncMenuAfterAuth() async {
    if (!canPullMenu) return;
    final shopId = AuthSessionService.instance.shopId;
    if (shopId == null || shopId.isEmpty) return;

    final hasUnsyncedLocal = await _hasUnsyncedLocalMenu();
    if (hasUnsyncedLocal && canWriteMenu) {
      if (await _shouldPushLocalMenuToServer(shopId)) {
        await _pushLocalMenuToServer();
      }
    }

    await pullMenuIfStale(force: true);
  }

  /// Seed local SQLite menu to API when the server has no categories/products yet.
  /// Some APIs return menu version >= 1 before any items exist — version alone is not enough.
  Future<bool> _shouldPushLocalMenuToServer(String shopId) async {
    try {
      final snapshot = await _menuApi.getFullMenu(shopId);
      return shouldSeedLocalMenuToServer(
        menuVersion: snapshot.version,
        categoryCount: snapshot.categories.length,
        productCount: snapshot.products.length,
      );
    } catch (_) {
      try {
        final remote = await _shopsApi.getMenuVersion(shopId);
        return remote.version == 0;
      } catch (_) {
        return true;
      }
    }
  }

  Future<bool> _hasUnsyncedLocalMenu() async {
    final categories = await _db.getCategories();
    final products = await _db.getProducts();
    final hasUnsyncedCategory = categories.any(
      (category) =>
          category.serverId == null || category.serverId!.isEmpty,
    );
    final hasUnsyncedProduct = products.any(
      (product) => product.serverId == null || product.serverId!.isEmpty,
    );
    return hasUnsyncedCategory || hasUnsyncedProduct;
  }

  Future<void> _pushLocalMenuToServer() async {
    final shopId = AuthSessionService.instance.shopId!;
    final categories = await _db.getCategories();

    for (final category in categories) {
      if (category.serverId != null && category.serverId!.isNotEmpty) {
        continue;
      }
      final order = category.displayOrder > 0
          ? category.displayOrder
          : await _db.nextCategoryDisplayOrder();
      final response = await _menuApi.createCategory(
        shopId: shopId,
        name: category.name,
        displayOrder: order,
      );
      if (response.categoryId.isEmpty) {
        throw StateError(
          'Menu sync failed: server did not return categoryId for "${category.name}".',
        );
      }
      await _db.updateCategory(
        category.copyWith(serverId: response.categoryId, displayOrder: order),
      );
    }

    final products = await _db.getProducts();
    final regularProducts =
        products.where((product) => !product.isDeal).toList();
    final dealProducts = products.where((product) => product.isDeal).toList();

    for (final product in [...regularProducts, ...dealProducts]) {
      if (product.serverId != null && product.serverId!.isNotEmpty) {
        continue;
      }
      final category = await _db.getCategory(product.categoryId);
      final categoryServerId = category?.serverId;
      if (categoryServerId == null || categoryServerId.isEmpty) continue;

      final order = product.displayOrder > 0
          ? product.displayOrder
          : await _db.nextProductDisplayOrder(product.categoryId);

      final response = await _menuApi.createProduct(
        shopId: shopId,
        categoryId: categoryServerId,
        name: product.name,
        price: product.price,
        description: product.info,
        displayOrder: order,
        isAvailable: product.isVisible,
        isDeal: product.isDeal,
        dealComponents: await dealComponentsForProduct(product),
      );
      if (response.productId.isEmpty) {
        throw StateError(
          'Menu sync failed: server did not return productId for "${product.name}".',
        );
      }

      await _db.updateProduct(
        product.copyWith(serverId: response.productId, displayOrder: order),
      );
    }
  }

  Future<void> pullMenuIfStale({bool force = false}) async {
    await pullMenuWithRetry(force: force);
  }

  /// Pull with retries for transient API failures (Secondary/Display after pair).
  Future<MenuPullResult> pullMenuWithRetry({
    bool force = false,
    bool replaceLocalCatalog = false,
    int maxAttempts = _menuPullMaxAttempts,
    bool afterRecentPair = false,
  }) async {
    if (_inFlightPull != null) {
      return _inFlightPull!;
    }

    final pull = _pullMenuWithRetryImpl(
      force: force,
      replaceLocalCatalog: replaceLocalCatalog,
      maxAttempts: maxAttempts,
      afterRecentPair: afterRecentPair,
    );
    _inFlightPull = pull;
    try {
      return await pull;
    } finally {
      if (identical(_inFlightPull, pull)) {
        _inFlightPull = null;
      }
    }
  }

  Future<MenuPullResult> _pullMenuWithRetryImpl({
    bool force = false,
    bool replaceLocalCatalog = false,
    int maxAttempts = _menuPullMaxAttempts,
    bool afterRecentPair = false,
  }) async {
    if (!canPullMenu) {
      return const MenuPullResult(outcome: MenuPullOutcome.skipped);
    }
    final shopId = AuthSessionService.instance.shopId;
    if (shopId == null || shopId.isEmpty) {
      return const MenuPullResult(outcome: MenuPullOutcome.skipped);
    }

    if (!force) {
      try {
        final remote = await _shopsApi.getMenuVersion(shopId);
        final cached = await getCachedMenuVersion(shopId);
        if (cached != null && cached == remote.version) {
          _lastPullError = null;
          return MenuPullResult(
            outcome: MenuPullOutcome.success,
            attempts: 0,
          );
        }
      } catch (e) {
        if (!isRetryableMenuPullError(e)) {
          _lastPullError = formatMenuPullErrorMessage(e);
          notifyListeners();
          return MenuPullResult(
            outcome: MenuPullOutcome.failed,
            errorMessage: _lastPullError,
            attempts: 1,
          );
        }
      }
    }

    if (afterRecentPair) {
      await Future<void>.delayed(_pairedMenuSettleDelay);
      await _waitForMenuApiReady(shopId);
    }

    _isPulling = true;
    _lastPullError = null;
    notifyListeners();

    Object? lastError;
    var attempts = 0;
    MenuPullResult? success;
    try {
      for (var attempt = 1; attempt <= maxAttempts; attempt++) {
        attempts = attempt;
        try {
          final cachedVersion =
              force ? null : await getCachedMenuVersion(shopId);
          final snapshot = await _menuApi.getFullMenu(
            shopId,
            sinceVersion: cachedVersion,
          );
          if (snapshot.unchanged) {
            await _saveMenuVersion(shopId, snapshot.version);
            _lastPullError = null;
            success = MenuPullResult(
              outcome: MenuPullOutcome.success,
              attempts: attempt,
            );
            break;
          }
          if (replaceLocalCatalog) {
            await _db.clearCatalog();
          }
          await _applyMenuSnapshot(snapshot);
          await _saveMenuVersion(shopId, snapshot.version);
          _lastPullError = null;
          success = MenuPullResult(
            outcome: MenuPullOutcome.success,
            attempts: attempt,
          );
          break;
        } catch (e) {
          lastError = e;
          debugPrint(
            'MenuSync: GET menu failed shopId=$shopId '
            'attempt=$attempt/$maxAttempts error=$e',
          );
          if (attempt < maxAttempts && isRetryableMenuPullError(e)) {
            await Future<void>.delayed(
              Duration(milliseconds: menuPullRetryDelayMs(attempt)),
            );
            continue;
          }
          break;
        }
      }
    } finally {
      _isPulling = false;
      notifyListeners();
    }

    if (success != null) return success;

    _lastPullError = lastError != null
        ? formatMenuPullErrorMessage(lastError!)
        : 'Menu sync failed. Check your connection and try again.';
    notifyListeners();
    return MenuPullResult(
      outcome: MenuPullOutcome.failed,
      errorMessage: _lastPullError,
      attempts: attempts,
    );
  }

  Future<void> pullMenu() async {
    await pullMenuWithRetry(force: true);
  }

  bool get _isPairedDeviceMode {
    final mode = AppModeService.instance.appMode;
    return mode == AppMode.secondary || mode == AppMode.display;
  }

  /// Full cloud replace for Secondary/Display — server menu is the source of truth.
  Future<MenuPullResult> pullMenuForPairedDevice({
    bool force = true,
    bool afterRecentPair = false,
  }) {
    return pullMenuWithRetry(
      force: force,
      replaceLocalCatalog: _isPairedDeviceMode,
      maxAttempts: _pairedMenuPullMaxAttempts,
      afterRecentPair: afterRecentPair,
    );
  }

  /// Probes GET /menu/version after pair (500ms → 1s → 2s per API guide §5.2).
  Future<void> _waitForMenuApiReady(String shopId) async {
    for (var probe = 0; probe < _menuVersionProbeMaxAttempts; probe++) {
      try {
        await _shopsApi.getMenuVersion(shopId);
        return;
      } catch (e) {
        debugPrint(
          'MenuSync: menu/version probe $probe failed shopId=$shopId error=$e',
        );
        if (!isRetryableMenuPullError(e)) return;
        if (probe < _menuVersionProbeMaxAttempts - 1) {
          await Future<void>.delayed(
            Duration(milliseconds: menuVersionProbeDelayMs(probe)),
          );
        }
      }
    }
  }

  Future<void> _applyMenuSnapshot(MenuSnapshot snapshot) async {
    final categoryServerToLocal = await _db.getCategoryLocalIdsByServerIds();
    final productServerToLocal = await _db.getProductLocalIdsByServerIds();
    final seenCategoryServerIds = <String>{};
    final seenProductServerIds = <String>{};

    for (final apiCat in snapshot.categories) {
      if (apiCat.categoryId.isEmpty) continue;
      seenCategoryServerIds.add(apiCat.categoryId);

      final existing = categoryServerToLocal[apiCat.categoryId] != null
          ? await _db.getCategory(categoryServerToLocal[apiCat.categoryId]!)
          : await _db.getCategoryByServerId(apiCat.categoryId);

      final category = Category(
        id: existing?.id,
        serverId: apiCat.categoryId,
        name: apiCat.name,
        imagePath: existing?.imagePath,
        isVisible: apiCat.isActive,
        displayOrder: apiCat.displayOrder > 0
            ? apiCat.displayOrder
            : (existing?.displayOrder ?? 0),
      );

      if (existing?.id != null) {
        await _db.updateCategory(category);
        categoryServerToLocal[apiCat.categoryId] = existing!.id!;
      } else {
        final localId = await _db.insertCategory(category);
        categoryServerToLocal[apiCat.categoryId] = localId;
      }
    }

    for (final apiProd in snapshot.products) {
      if (apiProd.productId.isEmpty) continue;
      seenProductServerIds.add(apiProd.productId);

      final localCategoryId = categoryServerToLocal[apiProd.categoryId];
      if (localCategoryId == null) continue;

      final existing = productServerToLocal[apiProd.productId] != null
          ? await _db.getProduct(productServerToLocal[apiProd.productId]!)
          : await _db.getProductByServerId(apiProd.productId);

      final dealList = _decodeDealComponents(
        apiProd.dealComponents,
        productServerToLocal,
      );

      final product = Product(
        id: existing?.id,
        serverId: apiProd.productId,
        name: apiProd.name,
        categoryId: localCategoryId,
        price: apiProd.price,
        info: apiProd.description ?? '',
        isDeal: apiProd.isDeal,
        productList: dealList,
        imagePath: existing?.imagePath,
        isVisible: apiProd.isAvailable,
        displayOrder: apiProd.displayOrder > 0
            ? apiProd.displayOrder
            : (existing?.displayOrder ?? 0),
      );

      if (existing?.id != null) {
        await _db.updateProduct(product);
        productServerToLocal[apiProd.productId] = existing!.id!;
      } else {
        final localId = await _db.insertProduct(product);
        productServerToLocal[apiProd.productId] = localId;
      }
    }

    await _hideMissingCloudItems(
      seenCategoryServerIds,
      seenProductServerIds,
    );
  }

  List<int>? _decodeDealComponents(
    List<ApiDealComponentDto>? components,
    Map<String, int> productServerToLocal,
  ) {
    if (components == null || components.isEmpty) return null;
    final ids = <int>[];
    for (final component in components) {
      final localId = productServerToLocal[component.productId];
      if (localId == null) continue;
      for (var i = 0; i < component.quantity; i++) {
        ids.add(localId);
      }
    }
    return ids.isEmpty ? null : ids;
  }

  Future<void> _hideMissingCloudItems(
    Set<String> categoryServerIds,
    Set<String> productServerIds,
  ) async {
    final categories = await _db.getCategories();
    for (final category in categories) {
      final sid = category.serverId;
      if (sid != null &&
          sid.isNotEmpty &&
          !categoryServerIds.contains(sid) &&
          category.isVisible) {
        await _db.updateCategory(category.copyWith(isVisible: false));
      }
    }

    final products = await _db.getProducts();
    for (final product in products) {
      final sid = product.serverId;
      if (sid != null &&
          sid.isNotEmpty &&
          !productServerIds.contains(sid) &&
          product.isVisible) {
        await _db.updateProduct(product.copyWith(isVisible: false));
      }
    }
  }

  Future<String?> serverIdForCategory(int localCategoryId) async {
    final category = await _db.getCategory(localCategoryId);
    return category?.serverId;
  }

  Future<String?> serverIdForProduct(int localProductId) async {
    final product = await _db.getProduct(localProductId);
    return product?.serverId;
  }

  Future<List<Map<String, dynamic>>?> dealComponentsForProduct(
    Product product,
  ) async {
    if (!product.isDeal || product.productList == null) return null;
    final counts = <int, int>{};
    for (final id in product.productList!) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final components = <Map<String, dynamic>>[];
    for (final entry in counts.entries) {
      final serverId = await serverIdForProduct(entry.key);
      if (serverId == null || serverId.isEmpty) continue;
      components.add({
        'productId': serverId,
        'quantity': entry.value,
      });
    }
    return components.isEmpty ? null : components;
  }

  Future<Category> createCategoryOnCloud(Category category) async {
    final shopId = AuthSessionService.instance.shopId!;
    final order = category.displayOrder > 0
        ? category.displayOrder
        : await _db.nextCategoryDisplayOrder();
    final response = await _menuApi.createCategory(
      shopId: shopId,
      name: category.name,
      displayOrder: order,
    );
    final localId = await _db.insertCategory(
      category.copyWith(serverId: response.categoryId, displayOrder: order),
    );
    return category.copyWith(
      id: localId,
      serverId: response.categoryId,
      displayOrder: order,
    );
  }

  Future<void> updateCategoryOnCloud(Category category) async {
    final shopId = AuthSessionService.instance.shopId!;
    final serverId = category.serverId;
    if (serverId == null || serverId.isEmpty) {
      await _db.updateCategory(category);
      return;
    }
    await _menuApi.updateCategory(
      shopId: shopId,
      categoryId: serverId,
      name: category.name,
      isActive: category.isVisible,
      displayOrder: category.displayOrder > 0 ? category.displayOrder : null,
    );
    await _db.updateCategory(category);
  }

  Future<void> deleteCategoryOnCloud(Category category) async {
    final shopId = AuthSessionService.instance.shopId!;
    if (category.serverId != null && category.serverId!.isNotEmpty) {
      await _menuApi.deleteCategory(
        shopId: shopId,
        categoryId: category.serverId!,
      );
    }
    if (category.id != null) {
      await _db.deleteCategory(category.id!);
    }
  }

  Future<Product> createProductOnCloud(Product product) async {
    final shopId = AuthSessionService.instance.shopId!;
    final category = await _db.getCategory(product.categoryId);
    final categoryServerId = category?.serverId;
    if (categoryServerId == null || categoryServerId.isEmpty) {
      final id = await _db.insertProduct(product);
      return product.copyWith(id: id);
    }

    final order = product.displayOrder > 0
        ? product.displayOrder
        : await _db.nextProductDisplayOrder(product.categoryId);

    final response = await _menuApi.createProduct(
      shopId: shopId,
      categoryId: categoryServerId,
      name: product.name,
      price: product.price,
      description: product.info,
      displayOrder: order,
      isAvailable: product.isVisible,
      isDeal: product.isDeal,
      dealComponents: await dealComponentsForProduct(product),
    );

    final localId = await _db.insertProduct(
      product.copyWith(serverId: response.productId, displayOrder: order),
    );
    return product.copyWith(
      id: localId,
      serverId: response.productId,
      displayOrder: order,
    );
  }

  Future<void> updateProductOnCloud(Product product) async {
    final shopId = AuthSessionService.instance.shopId!;
    final category = await _db.getCategory(product.categoryId);
    final categoryServerId = category?.serverId ?? '';
    final serverId = product.serverId;

    if (serverId == null || serverId.isEmpty || categoryServerId.isEmpty) {
      await _db.updateProduct(product);
      return;
    }

    await _menuApi.updateProduct(
      shopId: shopId,
      productId: serverId,
      categoryId: categoryServerId,
      name: product.name,
      price: product.price,
      description: product.info,
      isAvailable: product.isVisible,
      isDeal: product.isDeal,
      displayOrder: product.displayOrder > 0 ? product.displayOrder : null,
      dealComponents: await dealComponentsForProduct(product),
    );
    await _db.updateProduct(product);
  }

  /// Persists local display orders, then pushes each linked item to the cloud.
  Future<void> pushCategoryDisplayOrders(List<Category> ordered) async {
    await _db.saveCategoryDisplayOrders(ordered);
    if (!canWriteMenu) return;

    final shopId = AuthSessionService.instance.shopId!;
    final categories = await _db.getCategories();
    for (final category in categories) {
      final serverId = category.serverId;
      if (serverId == null || serverId.isEmpty) continue;
      await _menuApi.updateCategory(
        shopId: shopId,
        categoryId: serverId,
        name: category.name,
        isActive: category.isVisible,
        displayOrder: category.displayOrder,
      );
    }
  }

  Future<void> pushProductDisplayOrders(List<Product> ordered) async {
    await _db.saveProductDisplayOrders(ordered);
    if (!canWriteMenu) return;

    final shopId = AuthSessionService.instance.shopId!;
    for (var i = 0; i < ordered.length; i++) {
      final product = ordered[i];
      final serverId = product.serverId;
      if (serverId == null || serverId.isEmpty) continue;
      final category = await _db.getCategory(product.categoryId);
      final categoryServerId = category?.serverId;
      if (categoryServerId == null || categoryServerId.isEmpty) continue;

      await _menuApi.updateProduct(
        shopId: shopId,
        productId: serverId,
        categoryId: categoryServerId,
        name: product.name,
        price: product.price,
        description: product.info,
        isAvailable: product.isVisible,
        isDeal: product.isDeal,
        displayOrder: i + 1,
        dealComponents: await dealComponentsForProduct(product),
      );
    }
  }

  Future<void> deleteProductOnCloud(Product product) async {
    final shopId = AuthSessionService.instance.shopId!;
    if (product.serverId != null && product.serverId!.isNotEmpty) {
      await _menuApi.deleteProduct(
        shopId: shopId,
        productId: product.serverId!,
      );
    }
    if (product.id != null) {
      await _db.deleteProduct(product.id!);
    }
  }
}
