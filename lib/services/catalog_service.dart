import '../models/category.dart';
import '../models/product.dart';
import '../widgets/dbHelper.dart';
import 'menu_sync_service.dart';

/// Menu CRUD facade: local SQLite always; cloud API when Primary + authenticated.
class CatalogService {
  CatalogService._();

  static final CatalogService instance = CatalogService._();

  final DbHelper _db = DbHelper();
  final MenuSyncService _menu = MenuSyncService.instance;

  Future<int> createCategory(Category category) async {
    if (_menu.canWriteMenu) {
      final saved = await _menu.createCategoryOnCloud(category);
      return saved.id!;
    }
    return _db.insertCategory(category);
  }

  Future<void> updateCategory(Category category) async {
    if (_menu.canWriteMenu) {
      await _menu.updateCategoryOnCloud(category);
      return;
    }
    await _db.updateCategory(category);
  }

  Future<void> deleteCategory(int localId) async {
    final category = await _db.getCategory(localId);
    if (category == null) return;
    if (_menu.canWriteMenu) {
      await _menu.deleteCategoryOnCloud(category);
      return;
    }
    await _db.deleteCategory(localId);
  }

  Future<int> createProduct(Product product) async {
    if (_menu.canWriteMenu) {
      final saved = await _menu.createProductOnCloud(product);
      return saved.id!;
    }
    return _db.insertProduct(product);
  }

  Future<void> updateProduct(Product product) async {
    if (_menu.canWriteMenu) {
      await _menu.updateProductOnCloud(product);
      return;
    }
    await _db.updateProduct(product);
  }

  Future<void> deleteProduct(int localId) async {
    final product = await _db.getProduct(localId);
    if (product == null) return;
    if (_menu.canWriteMenu) {
      await _menu.deleteProductOnCloud(product);
      return;
    }
    await _db.deleteProduct(localId);
  }

  Future<void> syncMenuFromCloud({bool force = false}) async {
    await _menu.pullMenuIfStale(force: force);
  }

  /// [ordered] is the full category list in the desired on-screen order.
  Future<void> reorderCategories(List<Category> ordered) async {
    if (_menu.canWriteMenu) {
      await _menu.pushCategoryDisplayOrders(ordered);
      return;
    }
    await _db.saveCategoryDisplayOrders(ordered);
  }

  /// [ordered] is products for one category (or a contiguous group) in desired order.
  Future<void> reorderProducts(List<Product> ordered) async {
    if (_menu.canWriteMenu) {
      await _menu.pushProductDisplayOrders(ordered);
      return;
    }
    await _db.saveProductDisplayOrders(ordered);
  }
}
