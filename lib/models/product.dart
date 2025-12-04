class Product {
  static const int lowStockThreshold = 5;

  final int? id;
  final String name;
  final String sku;
  final double price;
  final int stock;
  final String? imageUrl;

  Product({
    this.id,
    required this.name,
    required this.sku,
    required this.price,
    required this.stock,
    this.imageUrl,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    double parseDouble(dynamic v) {
      if (v == null) return 0.0;
      if (v is double) return v;
      if (v is int) return v.toDouble();
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v) ?? 0.0;
      return 0.0;
    }

    return Product(
      id: parseInt(json['id']),
      name: (json['name'] ?? '') as String,
      sku: (json['sku'] ?? '') as String,
      price: parseDouble(json['price']),
      stock: parseInt(json['stock']) ?? 0,
      imageUrl: json['image_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'sku': sku,
      'price': price,
      'stock': stock,
      if (imageUrl != null) 'image_url': imageUrl,
    };
  }

  Product copyWith({
    int? id,
    String? name,
    String? sku,
    double? price,
    int? stock,
    String? imageUrl,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }

  bool get isLowStock => stock < lowStockThreshold;
}
