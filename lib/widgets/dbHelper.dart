import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/category.dart';
import '../models/device/app_mode_config.dart';
import '../models/device/lcd_device.dart';
import '../models/device/secondary_account.dart';
import '../models/order.dart';
import '../models/order/order_status.dart';
import '../models/orderItem.dart';
import '../models/product.dart';
import '../models/sync/sync_queue_item.dart';
import '../models/sync/sync_status.dart';
import '../utils/app_prefs.dart';

class DbHelper {
  static final DbHelper _instance = DbHelper._internal();
  static Database? _database;

  factory DbHelper() {
    return _instance;
  }

  DbHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'fast_food.db');
    return await openDatabase(
      path,
      version: 16,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE categories ADD COLUMN imagePath TEXT');
      await db.execute('ALTER TABLE products ADD COLUMN imagePath TEXT');
    }
    if (oldVersion < 3) {
      // order_items.price was line total; now unit price (quantity * price = subtotal).
      await db.rawUpdate(
          'UPDATE order_items SET price = price / quantity WHERE quantity > 0');
    }
    if (oldVersion < 4) {
      await db.execute(
          'ALTER TABLE categories ADD COLUMN isVisible INTEGER NOT NULL DEFAULT 1');
      await db.execute(
          'ALTER TABLE products ADD COLUMN isVisible INTEGER NOT NULL DEFAULT 1');
    }
    if (oldVersion < 5) {
      await db.execute(
        "ALTER TABLE order_items ADD COLUMN productName TEXT NOT NULL DEFAULT ''",
      );
      await db.rawUpdate('''
        UPDATE order_items
        SET productName = (
          SELECT COALESCE(p.name, '')
          FROM products p
          WHERE p.id = order_items.productId
        )
        WHERE EXISTS (
          SELECT 1 FROM products p WHERE p.id = order_items.productId
        )
      ''');
    }
    if (oldVersion < 6) {
      await db.execute(
        'ALTER TABLE orders ADD COLUMN dateTimeEpoch INTEGER',
      );
      final rows = await db.query('orders', columns: ['id', 'dateTime']);
      for (final row in rows) {
        final id = row['id'] as int;
        final s = row['dateTime'] as String?;
        if (s == null || s.trim().isEmpty) continue;
        final dt = Order.parseStoredDateTime(s);
        if (dt == null) continue;
        await db.update(
          'orders',
          {
            'dateTimeEpoch': dt.millisecondsSinceEpoch,
            'dateTime': Order.formatStoredDateTime(dt),
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
    if (oldVersion < 7) {
      await db.execute(
        "ALTER TABLE orders ADD COLUMN status TEXT NOT NULL DEFAULT 'completed'",
      );
      await db.rawUpdate(
        "UPDATE orders SET status = 'completed' WHERE isProcessed = 1",
      );
      await db.rawUpdate(
        "UPDATE orders SET status = 'queued' WHERE isProcessed = 0 OR isProcessed IS NULL",
      );
      await db.execute('''
        CREATE TABLE app_mode_config (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          app_mode TEXT NOT NULL DEFAULT 'none',
          is_configured INTEGER NOT NULL DEFAULT 0,
          primary_ref_key TEXT,
          device_uuid TEXT NOT NULL UNIQUE,
          auth_token TEXT,
          shop_id TEXT,
          created_at INTEGER
        )
      ''');
    }
    if (oldVersion < 8) {
      await db.execute(
        'ALTER TABLE orders ADD COLUMN processing_started_at INTEGER',
      );
      await db.execute(
        'ALTER TABLE orders ADD COLUMN processing_ends_at INTEGER',
      );
      await db.execute(
        'ALTER TABLE orders ADD COLUMN ready_at INTEGER',
      );
    }
    if (oldVersion < 9) {
      await db.execute(
        'ALTER TABLE app_mode_config ADD COLUMN paired_lcd_local_id INTEGER',
      );
      await db.execute('''
        CREATE TABLE lcd_devices (
          local_id INTEGER PRIMARY KEY AUTOINCREMENT,
          device_id TEXT NOT NULL UNIQUE,
          device_name TEXT,
          reference_key TEXT NOT NULL UNIQUE,
          refresh_interval INTEGER NOT NULL DEFAULT 10,
          processing_duration_seconds INTEGER NOT NULL DEFAULT 300,
          max_concurrent_processing_orders INTEGER NOT NULL DEFAULT 3,
          show_categories TEXT,
          show_item_aggregate INTEGER NOT NULL DEFAULT 1,
          show_ready_column INTEGER NOT NULL DEFAULT 0,
          is_active INTEGER NOT NULL DEFAULT 1,
          paired_at INTEGER,
          last_active_at INTEGER,
          created_at INTEGER
        )
      ''');
    }
    if (oldVersion < 10) {
      await db.execute(
        'ALTER TABLE app_mode_config ADD COLUMN secondary_pairing_ref_key TEXT',
      );
      await db.execute(
        'ALTER TABLE app_mode_config ADD COLUMN secondary_identifier_letter TEXT',
      );
      await db.execute(
        'ALTER TABLE app_mode_config ADD COLUMN paired_secondary_local_id INTEGER',
      );
    }
    if (oldVersion < 11) {
      await db.execute('''
        CREATE TABLE secondary_accounts (
          local_id INTEGER PRIMARY KEY AUTOINCREMENT,
          account_id TEXT NOT NULL UNIQUE,
          identifier_letter TEXT NOT NULL UNIQUE,
          reference_key TEXT NOT NULL UNIQUE,
          display_name TEXT,
          charges_type TEXT NOT NULL DEFAULT 'none',
          charges_value REAL NOT NULL DEFAULT 0,
          is_active INTEGER NOT NULL DEFAULT 1,
          paired_at INTEGER,
          created_at INTEGER
        )
      ''');
    }
    if (oldVersion < 12) {
      await db.execute('ALTER TABLE orders ADD COLUMN server_id TEXT');
      await db.execute('ALTER TABLE orders ADD COLUMN client_request_id TEXT');
      await db.execute(
        'ALTER TABLE orders ADD COLUMN sync_status INTEGER NOT NULL DEFAULT 2',
      );
      await db.execute(
        'ALTER TABLE orders ADD COLUMN sync_attempts INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('ALTER TABLE orders ADD COLUMN last_sync_attempt INTEGER');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_orders_client_request_id '
        'ON orders(client_request_id) WHERE client_request_id IS NOT NULL',
      );
      await db.execute('''
        CREATE TABLE sync_queue (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          entity_type TEXT NOT NULL,
          entity_local_id INTEGER,
          operation TEXT NOT NULL,
          payload TEXT NOT NULL,
          priority INTEGER NOT NULL DEFAULT 0,
          status INTEGER NOT NULL DEFAULT 0,
          attempts INTEGER NOT NULL DEFAULT 0,
          max_attempts INTEGER NOT NULL DEFAULT 3,
          last_attempt_at INTEGER,
          error_message TEXT,
          created_at INTEGER
        )
      ''');
    }
    if (oldVersion < 13) {
      await db.execute(
        'ALTER TABLE app_mode_config ADD COLUMN paired_lcd_server_device_id TEXT',
      );
      await db.execute(
        'ALTER TABLE app_mode_config ADD COLUMN paired_secondary_account_id TEXT',
      );
    }
    if (oldVersion < 14) {
      await db.execute('ALTER TABLE categories ADD COLUMN server_id TEXT');
      await db.execute('ALTER TABLE products ADD COLUMN server_id TEXT');
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_categories_server_id '
        'ON categories(server_id) WHERE server_id IS NOT NULL',
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_products_server_id '
        'ON products(server_id) WHERE server_id IS NOT NULL',
      );
    }
    if (oldVersion < 15) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS pairing_assignments (
          device_uuid TEXT PRIMARY KEY,
          pairing_code TEXT,
          reference_key TEXT NOT NULL,
          created_at INTEGER NOT NULL
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_pairing_assignments_code '
        'ON pairing_assignments(pairing_code)',
      );
    }
    if (oldVersion < 16) {
      await db.execute(
        'ALTER TABLE categories ADD COLUMN displayOrder INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE products ADD COLUMN displayOrder INTEGER NOT NULL DEFAULT 0',
      );
      // Preserve previous newest-first feel: higher id → lower displayOrder.
      await db.rawUpdate(
        'UPDATE categories SET displayOrder = ('
        'SELECT COUNT(*) FROM categories c2 WHERE c2.id >= categories.id'
        ')',
      );
      await db.rawUpdate(
        'UPDATE products SET displayOrder = ('
        'SELECT COUNT(*) FROM products p2 '
        'WHERE p2.categoryId = products.categoryId AND p2.id >= products.id'
        ')',
      );
      await db.execute('''
        CREATE TABLE IF NOT EXISTS app_settings (
          key TEXT PRIMARY KEY NOT NULL,
          value TEXT
        )
      ''');
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        name TEXT,
        imagePath TEXT,
        isVisible INTEGER NOT NULL DEFAULT 1,
        displayOrder INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_id TEXT,
        name TEXT,
        categoryId INTEGER,
        price REAL,
        info TEXT,
        isDeal INTEGER,
        productList TEXT,
        imagePath TEXT,
        isVisible INTEGER NOT NULL DEFAULT 1,
        displayOrder INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY(categoryId) REFERENCES categories(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        orderNumber TEXT,
        customerDetails TEXT,
        dateTime TEXT,
        dateTimeEpoch INTEGER,
        totalPrice REAL,
        isProcessed INTEGER,
        isCashOnDelivery INTEGER,
        status TEXT NOT NULL DEFAULT 'completed',
        processing_started_at INTEGER,
        processing_ends_at INTEGER,
        ready_at INTEGER,
        server_id TEXT,
        client_request_id TEXT,
        sync_status INTEGER NOT NULL DEFAULT 2,
        sync_attempts INTEGER NOT NULL DEFAULT 0,
        last_sync_attempt INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE app_mode_config (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        app_mode TEXT NOT NULL DEFAULT 'none',
        is_configured INTEGER NOT NULL DEFAULT 0,
        primary_ref_key TEXT,
        device_uuid TEXT NOT NULL UNIQUE,
        auth_token TEXT,
        shop_id TEXT,
        paired_lcd_local_id INTEGER,
        paired_lcd_server_device_id TEXT,
        secondary_pairing_ref_key TEXT,
        secondary_identifier_letter TEXT,
        paired_secondary_local_id INTEGER,
        paired_secondary_account_id TEXT,
        created_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE lcd_devices (
        local_id INTEGER PRIMARY KEY AUTOINCREMENT,
        device_id TEXT NOT NULL UNIQUE,
        device_name TEXT,
        reference_key TEXT NOT NULL UNIQUE,
        refresh_interval INTEGER NOT NULL DEFAULT 10,
        processing_duration_seconds INTEGER NOT NULL DEFAULT 300,
        max_concurrent_processing_orders INTEGER NOT NULL DEFAULT 3,
        show_categories TEXT,
        show_item_aggregate INTEGER NOT NULL DEFAULT 1,
        show_ready_column INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        paired_at INTEGER,
        last_active_at INTEGER,
        created_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE secondary_accounts (
        local_id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id TEXT NOT NULL UNIQUE,
        identifier_letter TEXT NOT NULL UNIQUE,
        reference_key TEXT NOT NULL UNIQUE,
        display_name TEXT,
        charges_type TEXT NOT NULL DEFAULT 'none',
        charges_value REAL NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1,
        paired_at INTEGER,
        created_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE order_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        orderId INTEGER,
        productId INTEGER,
        quantity INTEGER,
        price REAL,
        productName TEXT NOT NULL DEFAULT '',
        FOREIGN KEY(orderId) REFERENCES orders(id),
        FOREIGN KEY(productId) REFERENCES products(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_type TEXT NOT NULL,
        entity_local_id INTEGER,
        operation TEXT NOT NULL,
        payload TEXT NOT NULL,
        priority INTEGER NOT NULL DEFAULT 0,
        status INTEGER NOT NULL DEFAULT 0,
        attempts INTEGER NOT NULL DEFAULT 0,
        max_attempts INTEGER NOT NULL DEFAULT 3,
        last_attempt_at INTEGER,
        error_message TEXT,
        created_at INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE pairing_assignments (
        device_uuid TEXT PRIMARY KEY,
        pairing_code TEXT,
        reference_key TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_pairing_assignments_code ON pairing_assignments(pairing_code)',
    );

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY NOT NULL,
        value TEXT
      )
    ''');
  }

  /// Copies [sourcePath] into app documents and returns the new path, or null on failure.
  Future<String?> storeEntityImage(String sourcePath, String folder, int id) async {
    final src = File(sourcePath);
    if (!await src.exists()) return null;
    final root = await getApplicationDocumentsDirectory();
    final destDir = Directory(join(root.path, 'entity_images', folder));
    await destDir.create(recursive: true);
    var ext = extension(sourcePath).toLowerCase();
    if (ext.isEmpty || ext.length > 8) ext = '.jpg';
    final destPath = join(destDir.path, '$id$ext');
    await src.copy(destPath);
    return destPath;
  }

  Future<Category?> getCategoryByServerId(String serverId) async {
    final db = await database;
    final rows = await db.query(
      'categories',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return rows.isNotEmpty ? Category.fromMap(rows.first) : null;
  }

  Future<Product?> getProductByServerId(String serverId) async {
    final db = await database;
    final rows = await db.query(
      'products',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return rows.isNotEmpty ? Product.fromMap(rows.first) : null;
  }

  Future<Map<String, int>> getCategoryLocalIdsByServerIds() async {
    final db = await database;
    final rows = await db.query(
      'categories',
      columns: ['id', 'server_id'],
      where: 'server_id IS NOT NULL',
    );
    final map = <String, int>{};
    for (final row in rows) {
      final sid = row['server_id'] as String?;
      final id = row['id'] as int?;
      if (sid != null && id != null) map[sid] = id;
    }
    return map;
  }

  Future<Map<String, int>> getProductLocalIdsByServerIds() async {
    final db = await database;
    final rows = await db.query(
      'products',
      columns: ['id', 'server_id'],
      where: 'server_id IS NOT NULL',
    );
    final map = <String, int>{};
    for (final row in rows) {
      final sid = row['server_id'] as String?;
      final id = row['id'] as int?;
      if (sid != null && id != null) map[sid] = id;
    }
    return map;
  }

  // Category operations
  Future<int> insertCategory(Category category) async {
    final db = await database;
    if (category.displayOrder <= 0) {
      category.displayOrder = await nextCategoryDisplayOrder();
    }
    return await db.insert('categories', category.toMap());
  }

  Future<Category?> getCategory(int id) async {
    final db = await database;
    var result = await db.query('categories', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? Category.fromMap(result.first) : null;
  }

  Future<List<Category>> getCategories() async {
    final db = await database;
    var result = await db.query(
      'categories',
      orderBy: 'displayOrder ASC, id ASC',
    );
    return result.isNotEmpty
        ? result.map((p) => Category.fromMap(p)).toList()
        : [];
  }

  Future<int> updateCategory(Category category) async {
    final db = await database;
    return await db.update('categories', category.toMap(),
        where: 'id = ?', whereArgs: [category.id]);
  }

  Future<int> deleteCategory(int id) async {
    final db = await database;
    return await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  // Product operations
  Future<int> insertProduct(Product product) async {
    final db = await database;
    if (product.displayOrder <= 0) {
      product.displayOrder = await nextProductDisplayOrder(product.categoryId);
    }
    return await db.insert('products', product.toMap());
  }

  Future<Product?> getProduct(int id) async {
    final db = await database;
    var result = await db.query('products', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? Product.fromMap(result.first) : null;
  }

  Future<List<Product>> getProducts() async {
    final db = await database;
    var result = await db.query(
      'products',
      orderBy: 'displayOrder ASC, id ASC',
    );
    return result.isNotEmpty
        ? result.map((p) => Product.fromMap(p)).toList()
        : [];
  }

  /// Products in visible categories only — includes hidden products (`p.isVisible = 0`)
  /// so the Products tab can show them and toggle visibility. Catalog / orders use
  /// [getVisibleCatalogProducts] instead.
  Future<List<Product>> getProductsInVisibleCategories() async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT p.* FROM products p
      INNER JOIN categories c ON c.id = p.categoryId
      WHERE c.isVisible = 1
      ORDER BY p.displayOrder ASC, p.id ASC
    ''');
    return maps.map((m) => Product.fromMap(m)).toList();
  }

  Future<int> updateProduct(Product product) async {
    final db = await database;
    return await db.update('products', product.toMap(),
        where: 'id = ?', whereArgs: [product.id]);
  }

  Future<int> deleteProduct(int id) async {
    final db = await database;
    return await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  /// Removes all local categories and products (used before a full cloud menu pull).
  Future<void> clearCatalog() async {
    final db = await database;
    await db.delete('products');
    await db.delete('categories');
  }

  Future<List<Category>> getVisibleCategories() async {
    final db = await database;
    final result = await db.query(
      'categories',
      where: 'isVisible = ?',
      whereArgs: [1],
      orderBy: 'displayOrder ASC, id ASC',
    );
    return result.isNotEmpty
        ? result.map((p) => Category.fromMap(p)).toList()
        : [];
  }

  Future<List<Product>> getVisibleCatalogProducts() async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT p.* FROM products p
      INNER JOIN categories c ON c.id = p.categoryId
      WHERE p.isVisible = 1 AND c.isVisible = 1
      ORDER BY p.displayOrder ASC, p.id ASC
    ''');
    return maps.map((m) => Product.fromMap(m)).toList();
  }

  Future<List<Product>> getNonDealProducts() async {
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT p.* FROM products p
      INNER JOIN categories c ON c.id = p.categoryId
      WHERE p.isDeal = 0 AND p.isVisible = 1 AND c.isVisible = 1
      ORDER BY p.displayOrder ASC, p.id ASC
    ''');
    return maps.map((m) => Product.fromMap(m)).toList();
  }

  Future<int> nextCategoryDisplayOrder() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(MAX(displayOrder), 0) + 1 AS next FROM categories',
    );
    return (rows.first['next'] as num?)?.toInt() ?? 1;
  }

  Future<int> nextProductDisplayOrder(int categoryId) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(MAX(displayOrder), 0) + 1 AS next FROM products '
      'WHERE categoryId = ?',
      [categoryId],
    );
    return (rows.first['next'] as num?)?.toInt() ?? 1;
  }

  /// Persists category order from a list already sorted as the user wants it shown.
  Future<void> saveCategoryDisplayOrders(List<Category> ordered) async {
    final db = await database;
    final batch = db.batch();
    for (var i = 0; i < ordered.length; i++) {
      final id = ordered[i].id;
      if (id == null) continue;
      batch.update(
        'categories',
        {'displayOrder': i + 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  /// Persists product order within one category (list already in desired order).
  Future<void> saveProductDisplayOrders(List<Product> ordered) async {
    final db = await database;
    final batch = db.batch();
    for (var i = 0; i < ordered.length; i++) {
      final id = ordered[i].id;
      if (id == null) continue;
      batch.update(
        'products',
        {'displayOrder': i + 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }

  // App settings (key/value) — survives OS cache clears better than SharedPreferences alone.
  Future<String?> getAppSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setAppSetting(String key, String? value) async {
    final db = await database;
    if (value == null) {
      await db.delete('app_settings', where: 'key = ?', whereArgs: [key]);
      return;
    }
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, String>> getAllAppSettings() async {
    final db = await database;
    final rows = await db.query('app_settings');
    final map = <String, String>{};
    for (final row in rows) {
      final k = row['key'] as String?;
      final v = row['value'] as String?;
      if (k != null && v != null) map[k] = v;
    }
    return map;
  }

  // Order operations
  Future<TimeOfDay> getSavedShiftStartTime() async {
    final saved =
        await getAppSetting(AppPrefs.timeLimit) ?? '09:00 AM'; // default 9 AM
    // saved format: HH:MM AM/PM  (e.g. "09:15 PM")

    final parts = saved.split(RegExp(r'[: ]')); // ['09','15','PM']
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    final ampm = parts[2];

    // Convert to 24-hour
    int hour24 = hour % 12;
    if (ampm == 'PM') hour24 += 12;

    return TimeOfDay(hour: hour24, minute: minute);
  }

  Future<DateTime> getShiftStart() async {
    final now = DateTime.now();
    final savedTime = await getSavedShiftStartTime();

    final todayStart = DateTime(
      now.year,
      now.month,
      now.day,
      savedTime.hour,
      savedTime.minute,
    );

    // If current time is *before* today’s shift start,
    // we belong to yesterday’s shift.
    return now.isBefore(todayStart)
        ? todayStart.subtract(const Duration(days: 1))
        : todayStart;
  }

  Future<DateTime> getShiftEnd() async {
    final start = await getShiftStart();
    return start.add(const Duration(hours: 24));
  }

  Future<List<Order>> getShiftOrders() async {
    final db = await database;
    final start = await getShiftStart();
    final end = await getShiftEnd();

    final result = await db.query(
      'orders',
      where: 'dateTimeEpoch >= ? AND dateTimeEpoch < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'dateTimeEpoch DESC',
    );

    return result.isNotEmpty
        ? result.map((o) => Order.fromMap(o)).toList()
        : [];
  }

  Future<List<Order>> getShiftOrdersByStatuses(
    List<OrderStatus> statuses, {
    int? limit,
    bool oldestFirst = false,
  }) async {
    if (statuses.isEmpty) return [];
    final db = await database;
    final start = await getShiftStart();
    final end = await getShiftEnd();
    final placeholders = List.filled(statuses.length, '?').join(', ');
    final whereArgs = <Object>[
      start.millisecondsSinceEpoch,
      end.millisecondsSinceEpoch,
      ...statuses.map((s) => s.dbValue),
    ];

    final result = await db.query(
      'orders',
      where:
          'dateTimeEpoch >= ? AND dateTimeEpoch < ? AND status IN ($placeholders)',
      whereArgs: whereArgs,
      orderBy: oldestFirst ? 'dateTimeEpoch ASC' : 'dateTimeEpoch DESC',
      limit: limit,
    );

    return result.map((o) => Order.fromMap(o)).toList();
  }

  Future<int> countShiftOrdersByStatus(OrderStatus status) async {
    final db = await database;
    final start = await getShiftStart();
    final end = await getShiftEnd();
    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt FROM orders
      WHERE dateTimeEpoch >= ? AND dateTimeEpoch < ? AND status = ?
      ''',
      [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch, status.dbValue],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<List<Order>> getKitchenOrdersInShift({int? limit}) {
    return getShiftOrdersByStatuses(
      [OrderStatus.queued, OrderStatus.processing],
      limit: limit,
      oldestFirst: true,
    );
  }

  Future<String> getNextOrderNo({String? appLetterOverride}) async {
    final db = await database;
    final start = await getShiftStart();
    final end = await getShiftEnd();

    final storedLetter = await getAppSetting(AppPrefs.appLetter);
    final appLetter = (appLetterOverride ?? storedLetter ?? 'A')
        .trim()
        .toUpperCase();
    final maxLenRaw = await getAppSetting(AppPrefs.orderNoMaxLength);
    final orderNoMaxLength = int.tryParse(maxLenRaw ?? '') ?? 4;
    final prefix = '${appLetter}_';

    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) as cnt FROM orders
      WHERE dateTimeEpoch >= ? AND dateTimeEpoch < ?
        AND orderNumber LIKE ?
      ''',
      [
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
        '$prefix%',
      ],
    );

    final count = Sqflite.firstIntValue(result) ?? 0;
    return '$prefix${(count + 1).toString().padLeft(orderNoMaxLength, '0')}';
  }

  /// Rolling 24h window anchored in app_settings; resets when expired. Used to
  /// cap duplicate rows with the same [orderNumber] (e.g. repeated Save taps).
  Future<DateTimeRange> _orderNumberDedupWindow() async {
    final now = DateTime.now();
    final existingRaw = await getAppSetting(AppPrefs.orderDedupAnchorEpochMs);
    final existing = int.tryParse(existingRaw ?? '');
    DateTime anchor;
    if (existing == null) {
      anchor = DateTime(now.year, now.month, now.day);
      await setAppSetting(
        AppPrefs.orderDedupAnchorEpochMs,
        anchor.millisecondsSinceEpoch.toString(),
      );
    } else {
      anchor = DateTime.fromMillisecondsSinceEpoch(existing);
      final end = anchor.add(const Duration(hours: 24));
      if (now.isAfter(end)) {
        anchor = DateTime(now.year, now.month, now.day);
        await setAppSetting(
          AppPrefs.orderDedupAnchorEpochMs,
          anchor.millisecondsSinceEpoch.toString(),
        );
      }
    }
    final windowEnd = anchor.add(const Duration(hours: 24));
    return DateTimeRange(start: anchor, end: windowEnd);
  }

  /// How many orders already use [orderNumber] inside the current dedup window.
  Future<int> countOrdersWithSameNumberInDedupWindow(String orderNumber) async {
    final range = await _orderNumberDedupWindow();
    final db = await database;
    final startMs = range.start.millisecondsSinceEpoch;
    final endMs = range.end.millisecondsSinceEpoch;
    final result = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt FROM orders
      WHERE orderNumber = ? AND dateTimeEpoch >= ? AND dateTimeEpoch < ?
      ''',
      [orderNumber, startMs, endMs],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// At most two rows with the same order number per 24h window (blocks a 3rd).
  Future<bool> canInsertOrderWithNumber(String orderNumber) async {
    final n = await countOrdersWithSameNumberInDedupWindow(orderNumber);
    return n < 2;
  }

  Future<List<Map<String, dynamic>>> getSalesReport(
      DateTime start, DateTime end) async {
    final db = await database;

    final startMs = start.millisecondsSinceEpoch;
    final endMs = end.millisecondsSinceEpoch;

    // Label: latest order line's snapshot [productName] in range, then catalog, then placeholder.
    // Revenue still sums all lines (unit price × qty on each row).
    return await db.rawQuery('''
    SELECT 
      oi.productId AS productId,
      COALESCE(
        NULLIF(
          (
            SELECT TRIM(COALESCE(oi2.productName, ''))
            FROM order_items oi2
            INNER JOIN orders o2 ON o2.id = oi2.orderId
            WHERE oi2.productId = oi.productId
              AND o2.dateTimeEpoch BETWEEN ? AND ?
            ORDER BY oi2.id DESC
            LIMIT 1
          ),
          ''
        ),
        (SELECT p.name FROM products p WHERE p.id = oi.productId LIMIT 1),
        '(removed)'
      ) AS productName,
      SUM(oi.quantity) AS totalQty,
      SUM(oi.quantity * oi.price) AS totalPrice
    FROM order_items oi
    INNER JOIN orders o ON o.id = oi.orderId
    WHERE o.dateTimeEpoch BETWEEN ? AND ?
    GROUP BY oi.productId
    ORDER BY totalQty DESC
  ''', [startMs, endMs, startMs, endMs]);
  }

  /// Orders whose [dateTime] falls in the same inclusive range as [getSalesReport].
  Future<List<Order>> getOrdersForSalesReport(
      DateTime start, DateTime end) async {
    final db = await database;
    final startMs = start.millisecondsSinceEpoch;
    final endMs = end.millisecondsSinceEpoch;
    final result = await db.query(
      'orders',
      where: 'dateTimeEpoch BETWEEN ? AND ?',
      whereArgs: [startMs, endMs],
      orderBy: 'dateTimeEpoch DESC',
    );
    return result.isNotEmpty
        ? result.map((m) => Order.fromMap(m)).toList()
        : [];
  }

  Future<int> insertOrder(Order order, List<OrderItem> orderItems) async {
    print("-----Db Add Order-----");
    print(order);
    print(orderItems);

    final db = await database;
    final orderId = await db.insert('orders', order.toMap());
    for (var item in orderItems) {
      item.orderId = orderId;
      await db.insert('order_items', item.toMap());
    }
    return orderId;
  }

  Future<void> updateOrder(Order order, List<OrderItem> orderItems) async {
    final db = await database;
    await db.update('orders', order.toMap(),
        where: 'id = ?', whereArgs: [order.id]);
    await db.delete('order_items', where: 'orderId = ?', whereArgs: [order.id]);
    for (var item in orderItems) {
      item.orderId = order.id!;
      await db.insert('order_items', item.toMap());
    }
  }

  Future<void> updateOrderStatus(Order order) async {
    final db = await database;
    await db.update('orders', order.toMap(),
        where: 'id = ?', whereArgs: [order.id]);
  }

  Future<List<OrderItem>> getOrderItems(int orderId) async {
    final db = await database;
    var result = await db
        .query('order_items', where: 'orderId = ?', whereArgs: [orderId]);
    return result.isNotEmpty
        ? result.map((item) => OrderItem.fromMap(item)).toList()
        : [];
  }

  Future<void> deleteOrder(int orderId) async {
    final db = await database;
    await db.delete('order_items', where: 'orderId = ?', whereArgs: [orderId]);
    await db.delete('orders', where: 'id = ?', whereArgs: [orderId]);
  }

  Future<Order?> getOrder(int id) async {
    final db = await database;
    var result = await db.query('orders', where: 'id = ?', whereArgs: [id]);
    return result.isNotEmpty ? Order.fromMap(result.first) : null;
  }

  Future<List<Order>> getOrders() async {
    final db = await database;
    var result = await db.query('orders');
    return result.isNotEmpty
        ? result.map((o) => Order.fromMap(o)).toList()
        : [];
  }

  Future<List<Order>> getUnprocessedOrders(int limit) async {
    return getKitchenOrdersInShift(limit: limit);
  }

  // OrderItem operations
  Future<int> insertOrderItem(OrderItem orderItem) async {
    final db = await database;
    return await db.insert('order_items', orderItem.toMap());
  }

  Future<List<OrderItem>> getAllOrderItems() async {
    final db = await database;
    var result = await db.query('order_items');
    return result.isNotEmpty
        ? result.map((o) => OrderItem.fromMap(o)).toList()
        : [];
  }

  Future<List<OrderItem>> getOrderAllItems(int orderId) async {
    final db = await database;
    var result = await db
        .query('order_items', where: 'orderId = ?', whereArgs: [orderId]);
    return result.isNotEmpty
        ? result.map((o) => OrderItem.fromMap(o)).toList()
        : [];
  }

  Future<int> updateOrderItem(OrderItem orderItem) async {
    final db = await database;
    return await db.update('order_items', orderItem.toMap(),
        where: 'id = ?', whereArgs: [orderItem.id]);
  }

  Future<int> deleteOrderItem(int id) async {
    final db = await database;
    return await db.delete('order_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<AppModeConfig?> getAppModeConfig() async {
    final db = await database;
    final rows = await db.query('app_mode_config', limit: 1);
    if (rows.isEmpty) return null;
    return AppModeConfig.fromMap(rows.first);
  }

  Future<void> saveAppModeConfig(AppModeConfig config) async {
    final db = await database;
    if (config.id != null) {
      await db.update(
        'app_mode_config',
        config.toMap(),
        where: 'id = ?',
        whereArgs: [config.id],
      );
      return;
    }

    final existing = await getAppModeConfig();
    if (existing?.id != null) {
      await db.update(
        'app_mode_config',
        config.copyWith(id: existing!.id).toMap(),
        where: 'id = ?',
        whereArgs: [existing.id],
      );
    } else {
      await db.insert('app_mode_config', config.toMap());
    }
  }

  Future<void> clearAppModeConfig() async {
    final db = await database;
    await db.delete('app_mode_config');
  }

  Future<List<LcdDevice>> getLcdDevices() async {
    final db = await database;
    final rows = await db.query(
      'lcd_devices',
      orderBy: 'created_at DESC',
    );
    return rows.map(LcdDevice.fromMap).toList();
  }

  Future<LcdDevice?> getLcdDevice(int localId) async {
    final db = await database;
    final rows = await db.query(
      'lcd_devices',
      where: 'local_id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LcdDevice.fromMap(rows.first);
  }

  Future<LcdDevice?> getLcdDeviceByReferenceKey(String referenceKey) async {
    final db = await database;
    final rows = await db.query(
      'lcd_devices',
      where: 'reference_key = ?',
      whereArgs: [referenceKey.trim().toUpperCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LcdDevice.fromMap(rows.first);
  }

  Future<LcdDevice?> getDefaultActiveLcdDevice() async {
    final db = await database;
    final rows = await db.query(
      'lcd_devices',
      where: 'is_active = 1',
      orderBy: 'created_at ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return LcdDevice.fromMap(rows.first);
  }

  Future<int> insertLcdDevice(LcdDevice device) async {
    final db = await database;
    return await db.insert('lcd_devices', device.toMap());
  }

  Future<void> updateLcdDevice(LcdDevice device) async {
    final db = await database;
    await db.update(
      'lcd_devices',
      device.toMap(),
      where: 'local_id = ?',
      whereArgs: [device.localId],
    );
  }

  Future<void> deleteLcdDevice(int localId) async {
    final db = await database;
    await db.delete(
      'lcd_devices',
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<void> touchLcdDeviceActivity(int localId) async {
    final db = await database;
    await db.update(
      'lcd_devices',
      {'last_active_at': DateTime.now().millisecondsSinceEpoch},
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<List<SecondaryAccount>> getSecondaryAccounts({bool activeOnly = false}) async {
    final db = await database;
    final rows = await db.query(
      'secondary_accounts',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'identifier_letter ASC',
    );
    return rows.map(SecondaryAccount.fromMap).toList();
  }

  Future<SecondaryAccount?> getSecondaryAccount(int localId) async {
    final db = await database;
    final rows = await db.query(
      'secondary_accounts',
      where: 'local_id = ?',
      whereArgs: [localId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return SecondaryAccount.fromMap(rows.first);
  }

  Future<SecondaryAccount?> getSecondaryAccountByReferenceKey(String referenceKey) async {
    final db = await database;
    final rows = await db.query(
      'secondary_accounts',
      where: 'reference_key = ?',
      whereArgs: [referenceKey.trim().toUpperCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return SecondaryAccount.fromMap(rows.first);
  }

  Future<bool> isSecondaryLetterAvailable(String letter, {int? exceptLocalId}) async {
    final db = await database;
    final normalized = letter.trim().toUpperCase();
    final rows = await db.query(
      'secondary_accounts',
      where: exceptLocalId == null
          ? 'identifier_letter = ?'
          : 'identifier_letter = ? AND local_id != ?',
      whereArgs: exceptLocalId == null
          ? [normalized]
          : [normalized, exceptLocalId],
      limit: 1,
    );
    return rows.isEmpty;
  }

  Future<int> insertSecondaryAccount(SecondaryAccount account) async {
    final db = await database;
    return await db.insert('secondary_accounts', account.toMap());
  }

  Future<void> updateSecondaryAccount(SecondaryAccount account) async {
    final db = await database;
    await db.update(
      'secondary_accounts',
      account.toMap(),
      where: 'local_id = ?',
      whereArgs: [account.localId],
    );
  }

  Future<void> deleteSecondaryAccount(int localId) async {
    final db = await database;
    await db.delete(
      'secondary_accounts',
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<void> savePairingAssignment({
    required String deviceUuid,
    required String referenceKey,
    String? pairingCode,
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'pairing_assignments',
      {
        'device_uuid': deviceUuid.toLowerCase(),
        'pairing_code': pairingCode?.toUpperCase(),
        'reference_key': referenceKey.trim().toUpperCase(),
        'created_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    if (pairingCode != null && pairingCode.isNotEmpty) {
      await db.insert(
        'pairing_assignments',
        {
          'device_uuid': pairingCode.toUpperCase(),
          'pairing_code': pairingCode.toUpperCase(),
          'reference_key': referenceKey.trim().toUpperCase(),
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<String?> getPairingAssignmentReferenceKey(String lookup) async {
    final db = await database;
    final normalized = lookup.trim();
    if (normalized.isEmpty) return null;

    for (final key in [normalized.toLowerCase(), normalized.toUpperCase()]) {
      final rows = await db.query(
        'pairing_assignments',
        columns: ['reference_key'],
        where: 'device_uuid = ? OR pairing_code = ?',
        whereArgs: [key, key],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        return rows.first['reference_key'] as String?;
      }
    }
    return null;
  }

  // Backup & Restore operations
  Future<void> exportBackup() async {
    final db = await database;
    final categories = await db.query('categories');
    final exportData = {
      'categories': await Future.wait(categories.map((cat) async {
        final products = await db.query(
          'products',
          where: 'categoryId = ?',
          whereArgs: [cat['id']],
        );
        return {
          'id': cat['id'],
          'name': cat['name'],
          'imagePath': cat['imagePath'],
          'isVisible': cat['isVisible'] ?? 1,
          'products': products
              .map((p) => {
                    'id': p['id'],
                    'name': p['name'],
                    'price': p['price'],
                    'info': p['info'] ?? '',
                    'isDeal': p['isDeal'],
                    'productList': p['productList'] ?? '[]',
                    'imagePath': p['imagePath'],
                    'isVisible': p['isVisible'] ?? 1,
                  })
              .toList()
        };
      }))
    };

    final backupData = jsonEncode({'Export Data': exportData});

    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}/pos_backup.txt');
    await file.writeAsString(backupData);

    print('Backup saved to: ${file.path}');
  }

  Future<void> importBackup() async {
    final db = await database;
    final result = await FilePicker.platform
        .pickFiles(type: FileType.custom, allowedExtensions: ['txt', 'json']);
    if (result == null) return;

    final file = File(result.files.single.path!);
    final jsonData = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    final exportBlock =
        (jsonData['Export Data'] as Map<String, dynamic>?) ?? jsonData;
    final categoriesList =
        (exportBlock['categories'] as List<dynamic>?) ?? const [];

    final batch = db.batch();

    for (var cat in categoriesList) {
      // Insert category
      final catMap = Map<String, dynamic>.from(cat as Map);
      int catId = await db.insert(
          'categories',
          {
            'id': catMap['id'],
            'name': catMap['name'],
            'imagePath': catMap['imagePath'],
            'isVisible': catMap['isVisible'] ?? 1,
          },
          conflictAlgorithm: ConflictAlgorithm.replace);

      for (var prod in (catMap['products'] as List<dynamic>?) ?? const []) {
        final p = Map<String, dynamic>.from(prod as Map);
        await db.insert(
            'products',
            {
              'id': p['id'],
              'name': p['name'],
              'categoryId': catId,
              'price': p['price'],
              'info': p['info'],
              'isDeal': (p['isDeal'] == true || p['isDeal'] == 1) ? 1 : 0,
              'productList': p['productList'],
              'imagePath': p['imagePath'],
              'isVisible': p['isVisible'] ?? 1,
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    await batch.commit(noResult: true);
    print('Backup restored successfully');
  }

  // --- Sync queue ---

  Future<int> enqueueSyncQueueItem(SyncQueueItem item) async {
    final db = await database;
    return db.insert('sync_queue', item.toMap());
  }

  Future<List<SyncQueueItem>> getPendingSyncQueueItems({int limit = 20}) async {
    final db = await database;
    final rows = await db.query(
      'sync_queue',
      where: 'status = ? OR (status = ? AND attempts < max_attempts)',
      whereArgs: [
        SyncQueueStatus.pending.dbValue,
        SyncQueueStatus.failed.dbValue,
      ],
      orderBy: 'priority DESC, created_at ASC',
      limit: limit,
    );
    return rows.map(SyncQueueItem.fromMap).toList();
  }

  Future<bool> hasPendingOrderSyncQueue(int orderLocalId) async {
    final db = await database;
    final rows = await db.query(
      'sync_queue',
      columns: ['id'],
      where:
          'entity_type = ? AND entity_local_id = ? AND status IN (?, ?, ?)',
      whereArgs: [
        SyncEntityType.order.dbValue,
        orderLocalId,
        SyncQueueStatus.pending.dbValue,
        SyncQueueStatus.processing.dbValue,
        SyncQueueStatus.failed.dbValue,
      ],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> updateSyncQueueItem(SyncQueueItem item) async {
    if (item.id == null) return;
    final db = await database;
    await db.update(
      'sync_queue',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<Order?> getOrderByClientRequestId(String clientRequestId) async {
    final db = await database;
    final rows = await db.query(
      'orders',
      where: 'client_request_id = ?',
      whereArgs: [clientRequestId],
      limit: 1,
    );
    return rows.isNotEmpty ? Order.fromMap(rows.first) : null;
  }

  Future<Order?> getOrderByServerId(String serverId) async {
    if (serverId.trim().isEmpty) return null;
    final db = await database;
    final rows = await db.query(
      'orders',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return rows.isNotEmpty ? Order.fromMap(rows.first) : null;
  }

  Future<Order?> getOrderByOrderNumberInShift(String orderNumber) async {
    if (orderNumber.trim().isEmpty) return null;
    final db = await database;
    final start = await getShiftStart();
    final end = await getShiftEnd();
    final rows = await db.query(
      'orders',
      where: 'orderNumber = ? AND dateTimeEpoch BETWEEN ? AND ?',
      whereArgs: [orderNumber, start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'dateTimeEpoch DESC',
      limit: 1,
    );
    return rows.isNotEmpty ? Order.fromMap(rows.first) : null;
  }

  Future<void> updateOrderSyncState({
    required int orderId,
    String? serverId,
    String? clientRequestId,
    EntitySyncStatus? syncStatus,
    int? syncAttempts,
    int? lastSyncAttemptMs,
    OrderStatus? status,
  }) async {
    final db = await database;
    final patch = <String, Object?>{};
    if (serverId != null) patch['server_id'] = serverId;
    if (clientRequestId != null) patch['client_request_id'] = clientRequestId;
    if (syncStatus != null) patch['sync_status'] = syncStatus.dbValue;
    if (syncAttempts != null) patch['sync_attempts'] = syncAttempts;
    if (lastSyncAttemptMs != null) {
      patch['last_sync_attempt'] = lastSyncAttemptMs;
    }
    if (status != null) {
      patch['status'] = status.dbValue;
      patch['isProcessed'] = status == OrderStatus.completed ? 1 : 0;
    }
    if (patch.isEmpty) return;
    await db.update('orders', patch, where: 'id = ?', whereArgs: [orderId]);
  }

  Future<List<Order>> getOrdersPendingSync({int limit = 50}) async {
    final db = await database;
    final rows = await db.query(
      'orders',
      where: 'sync_status IN (?, ?)',
      whereArgs: [
        EntitySyncStatus.pending.dbValue,
        EntitySyncStatus.failed.dbValue,
      ],
      orderBy: 'id ASC',
      limit: limit,
    );
    return rows.map(Order.fromMap).toList();
  }

  Future<String?> getLatestSyncQueueErrorForOrder(int orderLocalId) async {
    final db = await database;
    final rows = await db.query(
      'sync_queue',
      columns: ['error_message'],
      where: 'entity_type = ? AND entity_local_id = ?',
      whereArgs: [SyncEntityType.order.dbValue, orderLocalId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['error_message'] as String?;
  }
}
