import 'package:woodyz/features/auth/domain/entities/auth_entities.dart';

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

User? _userFromProfiles(Object? rawProfiles) {
  if (rawProfiles is Map) {
    return User.fromJson(Map<String, dynamic>.from(rawProfiles));
  }
  if (rawProfiles is List && rawProfiles.isNotEmpty) {
    final first = rawProfiles.first;
    if (first is Map) {
      return User.fromJson(Map<String, dynamic>.from(first));
    }
  }
  return null;
}

class Review {
  final int? id;
  final int productId;
  final String userId;
  final double rating;
  final String review;
  final String? createdAt;
  final String? updatedAt;
  final User? user; // Join with profiles

  Review({
    this.id,
    required this.productId,
    required this.userId,
    required this.rating,
    required this.review,
    this.createdAt,
    this.updatedAt,
    this.user,
  });

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      id: _asNullableInt(json['id']),
      productId: _asInt(json['product_id']),
      userId: _asString(json['user_id']),
      rating: _asDouble(json['rating']),
      review: _asString(json['review']),
      createdAt: _asNullableString(json['created_at']),
      updatedAt: _asNullableString(json['updated_at']),
      user: _userFromProfiles(json['profiles']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'product_id': productId,
      'user_id': userId,
      'rating': rating,
      'review': review,
    };
  }
}
