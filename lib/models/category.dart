class Category {
  int? id;
  String? serverId;
  String name;
  String? imagePath;
  bool isVisible;
  int displayOrder;

  Category({
    this.id,
    this.serverId,
    required this.name,
    this.imagePath,
    this.isVisible = true,
    this.displayOrder = 0,
  });

  Category copyWith({
    int? id,
    String? serverId,
    String? name,
    String? imagePath,
    bool? isVisible,
    int? displayOrder,
  }) {
    return Category(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      isVisible: isVisible ?? this.isVisible,
      displayOrder: displayOrder ?? this.displayOrder,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'server_id': serverId,
      'name': name,
      'imagePath': imagePath,
      'isVisible': isVisible ? 1 : 0,
      'displayOrder': displayOrder,
    };
  }

  factory Category.fromMap(Map<String, dynamic> map) {
    final vis = map['isVisible'];
    return Category(
      id: map['id'],
      serverId: map['server_id'] as String?,
      name: map['name'],
      imagePath: map['imagePath'] as String?,
      isVisible: vis == null ? true : vis == 1,
      displayOrder: (map['displayOrder'] as int?) ?? 0,
    );
  }
}
