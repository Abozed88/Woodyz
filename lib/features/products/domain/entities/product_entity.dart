double _asDouble(Object? value, [double fallback = 0.0]) {
  if (value is num) return value.toDouble();
  if (value == null) return fallback;
  return double.tryParse(value.toString()) ?? fallback;
}

int _asInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value == null) return fallback;
  return int.tryParse(value.toString()) ?? fallback;
}

int? _asNullableInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value == null) return null;
  return int.tryParse(value.toString());
}

String _asString(Object? value, [String fallback = '']) {
  if (value == null) return fallback;
  if (value is String) return value;
  return value.toString();
}

String? _asNullableString(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  return value.toString();
}

enum ProductStatus {
  unavailable,
  inStock,
  onDemand,
  inProduction;

  String toDbString() {
    switch (this) {
      case ProductStatus.unavailable: return 'Unavailable';
      case ProductStatus.inStock: return 'In Stock';
      case ProductStatus.onDemand: return 'On Demand';
      case ProductStatus.inProduction: return 'In Production';
    }
  }

  static ProductStatus fromDbString(String status) {
    switch (status) {
      case 'Unavailable': return ProductStatus.unavailable;
      case 'In Stock': return ProductStatus.inStock;
      case 'On Demand': return ProductStatus.onDemand;
      case 'In Production': return ProductStatus.inProduction;
      default: return ProductStatus.inStock;
    }
  }

  String get displayName {
    switch (this) {
      case ProductStatus.unavailable: return 'Unavailable';
      case ProductStatus.inStock: return 'In Stock';
      case ProductStatus.onDemand: return 'On Demand';
      case ProductStatus.inProduction: return 'In Production';
    }
  }
}

class Product {
  int? id;
  String artisanId;
  String title;
  String description;
  double price;
  int stock;
  String category;
  String? material;
  String country;
  bool isAvailable;
  ProductStatus status;
  String? imageUrl; // Primary image URL
  List<String> additionalImages;
  double averageRating;
  int ratingCount;
  String? createdAt;
  String? updatedAt;

  Product({
    this.id,
    required this.artisanId,
    required this.title,
    required this.description,
    required this.price,
    this.stock = 1,
    required this.category,
    this.material,
    this.country = 'Lebanon',
    this.isAvailable = true,
    this.status = ProductStatus.inStock,
    this.imageUrl,
    this.additionalImages = const [],
    this.averageRating = 0.0,
    this.ratingCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  Product.init()
      : artisanId = '',
        title = '',
        description = '',
        price = 0.0,
        stock = 1,
        category = '',
        country = 'Lebanon',
        isAvailable = true,
        status = ProductStatus.inStock,
        averageRating = 0.0,
        ratingCount = 0,
        additionalImages = [];

  factory Product.fromJson(Map<String, dynamic> json) {
    // Handling joins from product_images if available
    String? primaryImg;
    final List<String> others = [];

    final rawImages = json['product_images'];
    if (rawImages is List && rawImages.isNotEmpty) {
      final images =
          rawImages.whereType<Map>().map((img) => img).toList(growable: false);

      if (images.isNotEmpty) {
        // Look for primary image
        Map primaryItem = images.first;
        for (final img in images) {
          if (img['is_primary'] == true) {
            primaryItem = img;
            break;
          }
        }
        primaryImg = _asNullableString(primaryItem['image_url']);

        // Collect additional images
        for (final img in images) {
          final url = _asNullableString(img['image_url']);
          if (url != null && url.isNotEmpty && url != primaryImg) {
            others.add(url);
          }
        }
      }
    }

    final rawAvailable = json['is_available'];

    return Product(
      id: _asNullableInt(json['id']),
      artisanId: _asString(json['artisan_id']),
      title: _asString(json['title']),
      description: _asString(json['description']),
      price: _asDouble(json['price']),
      stock: _asInt(json['stock'], 1),
      category: _asString(json['category']),
      material: _asNullableString(json['material']),
      country: _asString(json['country'], 'Lebanon'),
      isAvailable: rawAvailable is bool ? rawAvailable : true,
      status: ProductStatus.fromDbString(
        _asString(json['availability'], 'In Stock'),
      ),
      imageUrl: _asNullableString(json['image_url']) ?? primaryImg,
      additionalImages: others,
      averageRating: _asDouble(json['average_rating']),
      ratingCount: _asInt(json['rating_count']),
      createdAt: _asNullableString(json['created_at']),
      updatedAt: _asNullableString(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'artisan_id': artisanId,
      'title': title,
      'description': description,
      'price': price,
      'stock': stock,
      'category': category,
      'material': material,
      'country': country,
      'is_available': isAvailable,
      'availability': status.toDbString(),
    };
  }
}
