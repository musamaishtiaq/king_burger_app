class MenuSnapshot {
  const MenuSnapshot({
    required this.version,
    required this.categories,
    required this.products,
    this.updatedAtUtc,
    this.unchanged = false,
  });

  final int version;
  final String? updatedAtUtc;
  final bool unchanged;
  final List<ApiCategoryDto> categories;
  final List<ApiProductDto> products;

  factory MenuSnapshot.fromJson(Map<String, dynamic> json) {
    final rawCategories = json['categories'];
    final rawProducts = json['products'];
    return MenuSnapshot(
      version: (json['version'] as num?)?.toInt() ?? 0,
      updatedAtUtc: json['updatedAtUtc']?.toString(),
      unchanged: json['unchanged'] == true,
      categories: rawCategories is List
          ? rawCategories
              .whereType<Map<String, dynamic>>()
              .map(ApiCategoryDto.fromJson)
              .toList()
          : [],
      products: rawProducts is List
          ? rawProducts
              .whereType<Map<String, dynamic>>()
              .map(ApiProductDto.fromJson)
              .toList()
          : [],
    );
  }
}

class ApiCategoryDto {
  const ApiCategoryDto({
    required this.categoryId,
    required this.name,
    this.imageUrl,
    this.displayOrder = 0,
    this.isActive = true,
  });

  final String categoryId;
  final String name;
  final String? imageUrl;
  final int displayOrder;
  final bool isActive;

  factory ApiCategoryDto.fromJson(Map<String, dynamic> json) {
    return ApiCategoryDto(
      categoryId: json['categoryId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      imageUrl: json['imageUrl']?.toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isActive: json['isActive'] != false,
    );
  }
}

class ApiProductDto {
  const ApiProductDto({
    required this.productId,
    required this.categoryId,
    required this.name,
    required this.price,
    this.description,
    this.imageUrl,
    this.displayOrder = 0,
    this.isAvailable = true,
    this.isDeal = false,
    this.dealComponents,
  });

  final String productId;
  final String categoryId;
  final String name;
  final double price;
  final String? description;
  final String? imageUrl;
  final int displayOrder;
  final bool isAvailable;
  final bool isDeal;
  final List<ApiDealComponentDto>? dealComponents;

  factory ApiProductDto.fromJson(Map<String, dynamic> json) {
    final rawDeal = json['dealComponents'];
    List<ApiDealComponentDto>? dealComponents;
    if (rawDeal is List) {
      dealComponents = rawDeal
          .whereType<Map<String, dynamic>>()
          .map(ApiDealComponentDto.fromJson)
          .toList();
    }
    return ApiProductDto(
      productId: json['productId']?.toString() ?? '',
      categoryId: json['categoryId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0,
      description: json['description']?.toString(),
      imageUrl: json['imageUrl']?.toString(),
      displayOrder: (json['displayOrder'] as num?)?.toInt() ?? 0,
      isAvailable: json['isAvailable'] != false,
      isDeal: json['isDeal'] == true,
      dealComponents: dealComponents,
    );
  }
}

class ApiDealComponentDto {
  const ApiDealComponentDto({
    required this.productId,
    required this.quantity,
  });

  final String productId;
  final int quantity;

  factory ApiDealComponentDto.fromJson(Map<String, dynamic> json) {
    return ApiDealComponentDto(
      productId: json['productId']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
    );
  }
}

class CategoryCreateResponse {
  const CategoryCreateResponse({required this.categoryId});

  final String categoryId;

  factory CategoryCreateResponse.fromJson(Map<String, dynamic> json) {
    return CategoryCreateResponse(
      categoryId: json['categoryId']?.toString() ??
          json['id']?.toString() ??
          '',
    );
  }
}

class ProductCreateResponse {
  const ProductCreateResponse({required this.productId});

  final String productId;

  factory ProductCreateResponse.fromJson(Map<String, dynamic> json) {
    return ProductCreateResponse(
      productId: json['productId']?.toString() ??
          json['id']?.toString() ??
          '',
    );
  }
}
