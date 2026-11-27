import '../api_client.dart';
import '../../models/menu/menu_snapshot.dart';

class MenuApi {
  MenuApi(this._client);

  final ApiClient _client;

  Future<MenuSnapshot> getFullMenu(
    String shopId, {
    int? sinceVersion,
  }) async {
    return _client.requestData(
      () => _client.getJson(
        'shops/$shopId/menu',
        query: sinceVersion != null
            ? {'sinceVersion': sinceVersion.toString()}
            : null,
      ),
      MenuSnapshot.fromJson,
    );
  }

  Future<CategoryCreateResponse> createCategory({
    required String shopId,
    required String name,
    int displayOrder = 1,
    String? imageUrl,
  }) async {
    return _client.requestData(
      () => _client.postJson(
        'shops/$shopId/categories',
        body: {
          'name': name,
          'imageUrl': imageUrl,
          'displayOrder': displayOrder,
        },
      ),
      CategoryCreateResponse.fromJson,
    );
  }

  Future<void> updateCategory({
    required String shopId,
    required String categoryId,
    required String name,
    bool isActive = true,
    int? displayOrder,
    String? imageUrl,
  }) async {
    await _client.putJson(
      'shops/$shopId/categories/$categoryId',
      body: {
        'name': name,
        'isActive': isActive,
        if (displayOrder != null) 'displayOrder': displayOrder,
        'imageUrl': imageUrl,
      },
    );
  }

  Future<void> deleteCategory({
    required String shopId,
    required String categoryId,
  }) async {
    await _client.deleteJson('shops/$shopId/categories/$categoryId');
  }

  Future<ProductCreateResponse> createProduct({
    required String shopId,
    required String categoryId,
    required String name,
    required double price,
    String? description,
    int displayOrder = 1,
    bool isAvailable = true,
    bool isDeal = false,
    List<Map<String, dynamic>>? dealComponents,
  }) async {
    return _client.requestData(
      () => _client.postJson(
        'shops/$shopId/products',
        body: {
          'categoryId': categoryId,
          'name': name,
          'price': price,
          'description': description ?? '',
          'displayOrder': displayOrder,
          'isAvailable': isAvailable,
          'isDeal': isDeal,
          if (dealComponents != null) 'dealComponents': dealComponents,
        },
      ),
      ProductCreateResponse.fromJson,
    );
  }

  Future<void> updateProduct({
    required String shopId,
    required String productId,
    required String categoryId,
    required String name,
    required double price,
    String? description,
    bool isAvailable = true,
    bool isDeal = false,
    int? displayOrder,
    List<Map<String, dynamic>>? dealComponents,
  }) async {
    await _client.putJson(
      'shops/$shopId/products/$productId',
      body: {
        'categoryId': categoryId,
        'name': name,
        'price': price,
        'description': description ?? '',
        'isAvailable': isAvailable,
        'isDeal': isDeal,
        if (displayOrder != null) 'displayOrder': displayOrder,
        if (dealComponents != null) 'dealComponents': dealComponents,
      },
    );
  }

  Future<void> deleteProduct({
    required String shopId,
    required String productId,
  }) async {
    await _client.deleteJson('shops/$shopId/products/$productId');
  }
}
