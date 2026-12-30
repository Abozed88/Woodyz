import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/data/auth_service.dart';
import 'package:woodyz/features/products/domain/entities/product_entity.dart';
import 'package:woodyz/features/products/domain/entities/review_entity.dart';

export 'package:woodyz/features/products/domain/entities/product_entity.dart';
export 'package:woodyz/features/products/domain/entities/review_entity.dart';

final supabase = sb.Supabase.instance.client;

class ProductsProvider {
  String? _lastError;

  /// Friendly message describing the most recent failure, if any.
  String? get lastError => _lastError;

  Future<List<Product>> fetchData(
    int page,
    int limit,
    String category,
    String? query,
    String? artisanId, {
    double? minPrice,
    double? maxPrice,
    String? location,
    String? country,
    bool includeUnavailable = false,
  }) async {
    _lastError = null;
    try {
      var request = supabase
          .from('products')
          .select('*, product_images(*), profiles!inner(location, country)');

      if (!includeUnavailable) {
        request = request
            .neq('availability', 'Unavailable')
            .eq('is_available', true);
      }

      if (country != null) {
        request = request.eq('country', country);
      }

      if (category != "all") {
        request = request.eq('category', category);
      }

      if (query != null && query.isNotEmpty) {
        request = request.ilike('title', '%$query%');
      }

      if (artisanId != null && artisanId.isNotEmpty) {
        request = request.eq('artisan_id', artisanId);
      }

      if (minPrice != null) {
        request = request.gte('price', minPrice);
      }

      if (maxPrice != null) {
        request = request.lte('price', maxPrice);
      }

      if (location != null && location != "Any") {
        request = request.eq('profiles.location', location);
      }

      final response = await request
          .order('created_at', ascending: false)
          .range(page * limit, (page + 1) * limit - 1);

      return (response as List).map((json) => Product.fromJson(json)).toList();
    } catch (e) {
      debugPrint("Error in fetchData: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to load products. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<Product?> fetchProductById(int productId) async {
    _lastError = null;
    try {
      final response = await supabase
          .from('products')
          .select('*, product_images(*)')
          .eq('id', productId)
          .single();
      return Product.fromJson(response);
    } catch (e) {
      debugPrint("Error in fetchProductById: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to load product details. Please try again.',
      );
      return null;
    }
  }

  Future<List<Review>> fetchReviews(int productId) async {
    _lastError = null;
    try {
      final response = await supabase
          .from('product_reviews')
          .select('*, profiles(*)')
          .eq('product_id', productId)
          .order('created_at', ascending: false);

      return (response as List).map((json) => Review.fromJson(json)).toList();
    } catch (e) {
      debugPrint("Error in fetchReviews: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to load reviews. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<bool> addReview(
    int productId,
    String userId,
    double rating,
    String review,
  ) async {
    _lastError = null;
    try {
      await supabase.from('product_reviews').insert({
        'product_id': productId,
        'user_id': userId,
        'rating': rating,
        'review': review,
      });
      return true;
    } catch (e) {
      debugPrint("Error in addReview: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to submit your review. Please try again.',
      );
      return false;
    }
  }

  Future<Artisan> fetchArtisanData(String artisanId) async {
    _lastError = null;
    try {
      final profileData = await supabase
          .from('profiles')
          .select('*, artisans(*)')
          .eq('id', artisanId)
          .single();

      return Artisan.fromJson(profileData);
    } catch (e) {
      debugPrint("Error in fetchArtisanData: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to load artisan details. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<Product?> addProduct(
    Product p,
    File? primaryImage, [
    List<File>? additionalImages,
  ]) async {
    _lastError = null;
    try {
      // Fetch artisan country first
      final artisanData = await fetchArtisanData(p.artisanId);
      p.country = artisanData.country;

      final productData = await supabase
          .from('products')
          .insert(p.toJson())
          .select()
          .single();

      final newProduct = Product.fromJson(productData);
      final uploadedPaths = <String>[];

      try {
        // 1. Handle Primary Image
        if (primaryImage != null) {
          final uploadResult = await _uploadImage(newProduct.artisanId, primaryImage);
          uploadedPaths.add(uploadResult.path);

          await supabase.from('product_images').insert({
            'product_id': newProduct.id,
            'image_url': uploadResult.url,
            'storage_path': uploadResult.path,
            'is_primary': true,
          });

          newProduct.imageUrl = uploadResult.url;
        }

        // 2. Handle Additional Images
        if (additionalImages != null && additionalImages.isNotEmpty) {
          List<String> uploadedUrls = [];
          for (var file in additionalImages) {
            final uploadResult = await _uploadImage(newProduct.artisanId, file);
            uploadedPaths.add(uploadResult.path);

            await supabase.from('product_images').insert({
              'product_id': newProduct.id,
              'image_url': uploadResult.url,
              'storage_path': uploadResult.path,
              'is_primary': false,
            });
            uploadedUrls.add(uploadResult.url);
          }
          newProduct.additionalImages = uploadedUrls;
        }
      } catch (imageError) {
        // Roll back created product and uploaded images on partial failure
        if (uploadedPaths.isNotEmpty) {
          try {
            await supabase.storage.from('product-images').remove(uploadedPaths);
          } catch (_) {}
        }
        final createdId = newProduct.id;
        if (createdId != null) {
          try {
            await supabase.from('product_images').delete().eq('product_id', createdId);
            await supabase.from('products').delete().eq('id', createdId);
          } catch (_) {}
        }
        rethrow;
      }

      return newProduct;
    } catch (e) {
      debugPrint("Error in addProduct: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to upload product. Please try again.',
      );
      return null;
    }
  }

  Future<({String url, String path})> _uploadImage(
    String artisanId,
    File image,
  ) async {
    final path = image.path;
    final fileExt = path.contains('.')
        ? path.split('.').last.toLowerCase()
        : 'jpg';
    final fileName = '${DateTime.now().microsecondsSinceEpoch}.$fileExt';
    final filePath = '$artisanId/$fileName';

    final bytes = await image.readAsBytes();

    await supabase.storage.from('product-images').uploadBinary(
          filePath,
          bytes,
          fileOptions: sb.FileOptions(
            cacheControl: '3600',
            upsert: false,
            contentType: _getContentType(fileExt),
          ),
        );

    final publicUrl =
        supabase.storage.from('product-images').getPublicUrl(filePath);
    return (url: publicUrl, path: filePath);
  }

  String _getContentType(String extension) {
    switch (extension) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      default:
        return 'application/octet-stream';
    }
  }

  Future<bool> saveProduct(int productId, String userId) async {
    _lastError = null;
    try {
      await supabase.from('favorites').insert({
        'user_id': userId,
        'product_id': productId,
      });
      return true;
    } catch (e) {
      debugPrint("Error in saveProduct: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to update favorites. Please try again.',
      );
      return false;
    }
  }

  Future<bool> isProductSaved(int productId, String userId) async {
    final row = await supabase
        .from('favorites')
        .select('product_id')
        .match({'user_id': userId, 'product_id': productId})
        .maybeSingle();
    return row != null;
  }

  Future<bool> unsaveProduct(int productId, String userId) async {
    _lastError = null;
    try {
      await supabase
          .from('favorites')
          .delete()
          .match({'user_id': userId, 'product_id': productId});
      return true;
    } catch (e) {
      debugPrint("Error in unsaveProduct: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to update favorites. Please try again.',
      );
      return false;
    }
  }

  Future<bool> deleteProduct(int productId) async {
    _lastError = null;
    try {
      // 1. Get image paths to delete from storage
      final images = await supabase
          .from('product_images')
          .select('storage_path')
          .eq('product_id', productId);

      final List<String> paths = (images as List)
          .map((img) => img is Map ? img['storage_path'] : null)
          .whereType<String>()
          .where((path) => path.isNotEmpty)
          .toList();

      // 2. Delete files from storage
      if (paths.isNotEmpty) {
        await supabase.storage.from('product-images').remove(paths);
      }

      // 3. Delete related records explicitly to avoid constraint errors if cascades aren't set
      await supabase.from('product_images').delete().eq('product_id', productId);
      await supabase.from('product_reviews').delete().eq('product_id', productId);
      await supabase.from('favorites').delete().eq('product_id', productId);

      // 4. Finally delete the product
      await supabase.from('products').delete().eq('id', productId);

      return true;
    } catch (e) {
      debugPrint("Error in deleteProduct: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to delete product. Please try again.',
      );
      return false;
    }
  }

  Future<bool> updateProduct(Product p) async {
    _lastError = null;
    final productId = p.id;
    if (productId == null) {
      _lastError =
          'This product cannot be updated right now. Please refresh and try again.';
      return false;
    }
    try {
      await supabase
          .from('products')
          .update(p.toJson())
          .eq('id', productId);
      return true;
    } catch (e) {
      debugPrint("Error in updateProduct: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to update product. Please try again.',
      );
      return false;
    }
  }

  Future<List<Product>> fetchSaved(int page, int limit, String userId) async {
    _lastError = null;
    try {
      final response = await supabase
          .from('favorites')
          .select('product_id, products(*, product_images(*))')
          .eq('user_id', userId)
          .range(page * limit, (page + 1) * limit - 1);

      return (response as List).map((json) {
        final productJson = json['products'];
        if (productJson is Map<String, dynamic>) {
          return Product.fromJson(productJson);
        }
        if (productJson is Map) {
          return Product.fromJson(Map<String, dynamic>.from(productJson));
        }
        throw const FormatException('Saved product data is incomplete.');
      }).toList();
    } catch (e) {
      debugPrint("Error in fetchSaved: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to load saved products. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<bool> reportItem({
    required String reporterId,
    required String reportedId,
    required String type,
    required String reason,
  }) async {
    _lastError = null;
    try {
      await supabase.from('reports').insert({
        'reporter_id': reporterId,
        'reported_id': reportedId,
        'item_type': type,
        'reason': reason,
      });
      return true;
    } catch (e) {
      debugPrint("Error reporting item: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to submit report. Please try again.',
      );
      return false;
    }
  }
}
