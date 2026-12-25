import 'package:flutter/material.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/core/utils/date_snippet.dart';
import 'package:woodyz/features/auth/presentation/widgets/details_widgets.dart';
import 'package:woodyz/features/products/presentation/providers/products_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:woodyz/features/auth/presentation/providers/auth_provider.dart';
import 'package:woodyz/features/auth/presentation/pages/artisan/edit_product.dart';
import 'package:woodyz/features/auth/presentation/widgets/report_dialog.dart';
import 'package:lottie/lottie.dart';

class Details extends StatefulWidget {
  final Product p;
  final Artisan a;
  final Customer? u;
  final bool asArtisan;
  final bool alreadySaved;

  const Details({super.key, required this.p, required this.a,required this.u, required this.alreadySaved, this.asArtisan = false});

  @override
  State<Details> createState() => _DetailsState();
}

class _DetailsState extends State<Details> {
  late bool _saved;
  String? _displayImageUrl;
  
  List<Review> _reviews = [];
  bool _isLoadingReviews = true;
  bool _isSubmittingReview = false;
  bool _isDeleting = false;
  String? _reviewsError;
  double _userRating = 5.0;
  final TextEditingController _reviewController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _saved = widget.alreadySaved;
    _displayImageUrl = widget.p.imageUrl;
    _loadReviews();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadReviews() async {
    final productId = widget.p.id;
    if (productId == null) {
      if (mounted) {
        setState(() {
          _isLoadingReviews = false;
          _reviewsError = 'Unable to load reviews for this product.';
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isLoadingReviews = true;
        _reviewsError = null;
      });
    }

    final provider = ProductsProvider();
    try {
      final reviews = await provider.fetchReviews(productId);
      if (mounted) {
        setState(() {
          _reviews = reviews;
          _isLoadingReviews = false;
          _reviewsError = null;
        });
      }
    } catch (e) {
      debugPrint('Load reviews error: $e');
      if (mounted) {
        setState(() {
          _isLoadingReviews = false;
          _reviewsError = provider.lastError ??
              friendlyErrorMessage(
                e,
                fallback: 'Unable to load reviews. Please try again.',
              );
        });
      }
    }
  }

  Future<void> _submitReview() async {
    if (widget.u == null || _isSubmittingReview) return;

    final productId = widget.p.id;
    if (productId == null) {
      showAppMessage(
        context,
        'Unable to submit a review for this product right now.',
      );
      return;
    }

    final reviewText = _reviewController.text.trim();
    if (reviewText.isEmpty) {
      showAppMessage(context, 'Please write a review before submitting.');
      return;
    }

    setState(() => _isSubmittingReview = true);
    final provider = ProductsProvider();
    try {
      final success = await provider.addReview(
        productId,
        widget.u!.id,
        _userRating,
        reviewText,
      );

      if (!mounted) return;

      if (!success) {
        showAppMessage(
          context,
          provider.lastError ??
              'Unable to submit your review. Please try again.',
        );
        return;
      }

      _reviewController.clear();
      showAppMessage(context, 'Review submitted! Thank you.');
      await _loadReviews();

      // Refresh product to get the new average rating
      final updatedProduct = await provider.fetchProductById(productId);
      if (updatedProduct != null && mounted) {
        setState(() {
          widget.p.averageRating = updatedProduct.averageRating;
          widget.p.ratingCount = updatedProduct.ratingCount;
        });
      }
    } catch (e) {
      debugPrint('Submit review error: $e');
      if (mounted) {
        showAppError(
          context,
          e,
          fallback: 'Unable to submit your review. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmittingReview = false);
    }
  }

  Future<void> _deleteProduct() async {
    if (_isDeleting) return;

    final productId = widget.p.id;
    if (productId == null) {
      showAppMessage(context, 'Unable to delete this product right now.');
      return;
    }

    setState(() => _isDeleting = true);
    final provider = ProductsProvider();
    try {
      final success = await provider.deleteProduct(productId);
      if (!mounted) return;

      if (success) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.pop(context, true); // Return true to indicate deletion
        messenger?.showSnackBar(
          const SnackBar(content: Text("Product deleted successfully")),
        );
      } else {
        showAppMessage(
          context,
          provider.lastError ??
              'Unable to delete product. Please try again.',
        );
      }
    } catch (e) {
      debugPrint('Delete product error: $e');
      if (mounted) {
        showAppError(
          context,
          e,
          fallback: 'Unable to delete product. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Product", style: TextStyle(fontFamily: "Saira", fontWeight: FontWeight.bold)),
        content: const Text("Are you sure you want to delete this creation? This action cannot be undone.", style: TextStyle(fontFamily: "Saira")),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("CANCEL", style: TextStyle(color: Colors.grey, fontFamily: "Saira")),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteProduct();
            },
            child: const Text("DELETE", style: TextStyle(color: Colors.red, fontFamily: "Saira", fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _launchURL(String? username) async {
    final value = username?.trim() ?? '';
    if (value.isEmpty) {
      showAppMessage(
        context,
        "This artisan hasn't shared an Instagram username yet.",
      );
      return;
    }

    final Uri? url = Uri.tryParse(
      'https://instagram.com/${Uri.encodeComponent(value)}',
    );
    if (url == null) {
      showAppMessage(context, 'Unable to open this Instagram link.');
      return;
    }

    try {
      final canLaunch = await canLaunchUrl(url);
      if (!mounted) return;
      if (!canLaunch) {
        showAppMessage(
          context,
          'Unable to open Instagram. Please make sure Instagram or a browser is installed.',
        );
        return;
      }
      final launched = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        showAppMessage(context, 'Unable to open Instagram. Please try again.');
      }
    } catch (e) {
      debugPrint('Launch URL error: $e');
      if (mounted) {
        showAppMessage(context, 'Unable to open Instagram. Please try again.');
      }
    }
  }

  Widget _buildReviewItem(BuildContext context, Review review) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 20,
          onBackgroundImageError: (error, stackTrace) {},
          backgroundImage: review.user?.avatarUrl != null && review.user!.avatarUrl!.isNotEmpty
              ? NetworkImage(review.user!.avatarUrl!)
              : const AssetImage("assets/images/profile.webp") as ImageProvider,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    review.user?.fullName ?? "User",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFamily: "Saira",
                    ),
                  ),
                  Text(
                    formatDateSnippet(review.createdAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                ],
              ),
              Row(
                children: List.generate(5, (index) {
                  return Icon(
                    index < review.rating ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: primaryColor,
                    size: 16,
                  );
                }),
              ),
              const SizedBox(height: 4),
              Text(
                review.review,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  fontFamily: "Saira",
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.pop(context), 
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
        actions: [
          if (widget.asArtisan) ...[
            IconButton(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => EditProduct(p: widget.p)),
                );
                if (result == true && mounted) {
                  setState(() {}); // Refresh UI
                }
              },
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              onPressed: () => _showDeleteConfirmation(context),
              icon: const Icon(Icons.delete_outline, color: Colors.red),
            ),
          ] else if (widget.u != null) ...[
            if (widget.u!.role == 'customer')
              IconButton(
                icon: const Icon(Icons.report_problem_outlined, color: Colors.redAccent),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => ReportDialog(
                      reporterId: widget.u!.id,
                      reportedId: widget.p.id.toString(),
                      type: 'product',
                    ),
                  );
                },
              ),
            SizedBox(width: 15,),
            Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: BouncingIconButton(
                onPressed: () async {
                  final productId = widget.p.id;
                  if (productId == null) {
                    showAppMessage(
                      context,
                      'Unable to update favorites for this product right now.',
                    );
                    return;
                  }

                  final ProductsProvider productControl = ProductsProvider();
                  final bool wasSaved = _saved;

                  // Optimistic UI update
                  setState(() {
                    _saved = !wasSaved;
                  });

                  bool success = false;
                  if (!wasSaved) {
                    success = await productControl.saveProduct(productId, widget.u!.id);
                    if (success && mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.favorite, color: primaryColor),
                              const SizedBox(width: 8),
                              Text("Added to favorites!", style: TextStyle(color: primaryColor)),
                            ],
                          ),
                          backgroundColor: theme.colorScheme.surface,
                          showCloseIcon: true,
                          closeIconColor: primaryColor,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  } else {
                    success = await productControl.unsaveProduct(productId, widget.u!.id);
                    if (success && mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.favorite_border_outlined, color: primaryColor),
                              const SizedBox(width: 8),
                              Text("Removed from favorites!", style: TextStyle(color: primaryColor)),
                            ],
                          ),
                          backgroundColor: theme.colorScheme.surface,
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  }

                  // If failed, revert the state
                  if (!success && mounted) {
                    setState(() {
                      _saved = wasSaved;
                    });
                    showAppMessage(
                      this.context,
                      productControl.lastError ??
                          "Unable to update favorites. Please try again.",
                    );
                  }
                },
                icon: !_saved ? Icons.favorite_border_outlined : Icons.favorite,
                color: _saved ? Colors.red : theme.iconTheme.color,
              ),
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Product Image with AspectRatio to prevent deformity
                      GestureDetector(
                        onTap: () {
                          if (_displayImageUrl != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FullScreenImage(imageUrl: _displayImageUrl!),
                              ),
                            );
                          }
                        },
                        child: Hero(
                          tag: _displayImageUrl ?? 'product_image',
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              color: theme.colorScheme.surface,
                              child: AspectRatio(
                                aspectRatio: 4 / 3, // Natural landscape ratio for products
                                child: _displayImageUrl != null
                                  ? Image.network(
                                      _displayImageUrl!,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                      loadingBuilder: (context, child, loadingProgress) {
                                        if (loadingProgress == null) return child;
                                        return Center(
                                          child: CircularProgressIndicator(
                                            value: loadingProgress.expectedTotalBytes != null
                                                ? loadingProgress.cumulativeBytesLoaded / loadingProgress.expectedTotalBytes!
                                                : null,
                                            color: primaryColor,
                                          ),
                                        );
                                      },
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        color: theme.colorScheme.surface,
                                        child: Icon(Icons.broken_image_outlined, size: 64, color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
                                      ),
                                    )
                                  : Container(
                                      color: theme.colorScheme.surface,
                                      child: Icon(Icons.image_outlined, size: 64, color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Additional Images Row
                      if (widget.p.additionalImages.isNotEmpty)
                        SizedBox(
                          height: 70,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: widget.p.additionalImages.length + 1,
                            separatorBuilder: (context, index) => const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final String imgUrl = index == 0 
                                  ? (widget.p.imageUrl ?? '') 
                                  : widget.p.additionalImages[index - 1];
                              
                              if (imgUrl.isEmpty) return const SizedBox.shrink();

                              final bool isSelected = _displayImageUrl == imgUrl;

                              return GestureDetector(
                                onTap: () => setState(() => _displayImageUrl = imgUrl),
                                child: Container(
                                  width: 70,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected ? primaryColor : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.network(
                                      imgUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        color: theme.colorScheme.surface,
                                        child: const Icon(Icons.broken_image, size: 20),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 24),

                      // Category & Availability Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: primaryColor.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              widget.p.category.toUpperCase(),
                              style: TextStyle(
                                color: primaryColor,
                                fontFamily: "Saira",
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: (widget.p.isAvailable && widget.p.stock > 0) 
                                  ? Colors.green.withValues(alpha: 0.1) 
                                  : Colors.red.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: (widget.p.isAvailable && widget.p.stock > 0) 
                                    ? Colors.green.withValues(alpha: 0.3) 
                                    : Colors.red.withValues(alpha: 0.3)
                              ),
                            ),
                            child: Text(
                              (widget.p.isAvailable && widget.p.stock > 0) ? "AVAILABLE" : "SOLD OUT",
                              style: TextStyle(
                                color: (widget.p.isAvailable && widget.p.stock > 0) ? Colors.green : Colors.red,
                                fontFamily: "Saira",
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Title and Rating
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              widget.p.title,
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                                fontFamily: "Saira",
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.star_rounded, color: primaryColor, size: 20),
                                const SizedBox(width: 4),
                                Text(
                                  widget.p.averageRating.toStringAsFixed(1), 
                                  style: const TextStyle(fontWeight: FontWeight.bold)
                                ),
                                if (widget.p.ratingCount > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    "(${widget.p.ratingCount})",
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Price
                      Text(
                        "\$${widget.p.price.toStringAsFixed(2)}",
                        style: TextStyle(
                          color: primaryColor,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          fontFamily: "Saira",
                        ),
                      ),
                      const SizedBox(height: 24),

                      const Divider(thickness: 1),
                      const SizedBox(height: 24),

                      // Specifications Grid
                      const Text(
                        "Specifications",
                        style: TextStyle(
                          fontSize: 20, 
                          fontWeight: FontWeight.bold,
                          fontFamily: "Saira",
                        ),
                      ),
                      const SizedBox(height: 16),
                      Widget1(p: widget.p),
                      const SizedBox(height: 32),

                      const Text(
                        "Description",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFamily: "Saira",
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.p.description,
                        style: TextStyle(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                          fontSize: 16,
                          height: 1.5,
                          fontFamily: "Saira",
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Artisan Card
                      const Text(
                        "About the Artisan",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          fontFamily: "Saira",
                        ),
                      ),
                      const SizedBox(height: 16),
                      Widget2(artisan: widget.a, u: widget.u,),
                      const SizedBox(height: 40),

                      // Reviews Section
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            "Reviews",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              fontFamily: "Saira",
                            ),
                          ),
                          if (widget.p.ratingCount > 0)
                            Text(
                              "${widget.p.ratingCount} comments",
                              style: TextStyle(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                                fontSize: 14,
                                fontFamily: "Saira",
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      
                      if (_isLoadingReviews)
                        Center(
                          child: SizedBox(
                            height: 80,
                            width: 80,
                            child: RepaintBoundary(
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: Lottie.asset(
                                  'assets/animations/progressloading.json',
                                  key: const ValueKey('details_reviews_loading'),
                                ),
                              ),
                            ),
                          ),
                        )
                      else if (_reviewsError != null)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Column(
                              children: [
                                Text(
                                  _reviewsError!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                    fontFamily: "Saira",
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _isLoadingReviews ? null : _loadReviews,
                                  child: const Text("TRY AGAIN"),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (_reviews.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              widget.asArtisan? "No reviews yet!":
                              "No reviews yet. Be the first to rate!",
                              style: TextStyle(
                                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                                fontFamily: "Saira",
                              ),
                            ),
                          ),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _reviews.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 16),
                          itemBuilder: (context, index) {
                            final review = _reviews[index];
                            return _buildReviewItem(context, review);
                          },
                        ),
                      
                      const SizedBox(height: 32),

                      // Add Review Form (only for customers)
                      if (widget.u != null && !widget.asArtisan) ...[
                        const Text(
                          "Write a Review",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            fontFamily: "Saira",
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: List.generate(5, (index) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 10.0),
                                    child: BouncingIconButton(
                                      onPressed: () => setState(() => _userRating = index + 1.0),
                                      icon: index < _userRating ? Icons.star_rounded : Icons.star_outline_rounded,
                                      color: primaryColor,
                                      size: 32,
                                    ),
                                  );
                                }),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _reviewController,
                                maxLines: 3,
                                decoration: InputDecoration(
                                  hintText: "Share your thoughts about this product...",
                                  hintStyle: TextStyle(
                                    fontSize: 14,
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                                  ),
                                  filled: true,
                                  fillColor: theme.scaffoldBackgroundColor,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              widget.asArtisan? SizedBox(height: 20,) :
                              ElevatedButton(
                                onPressed: _isSubmittingReview ? null : _submitReview,
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(double.infinity, 50),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: _isSubmittingReview
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Text("SUBMIT REVIEW"),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],

                      // Timestamps
                      if (widget.p.updatedAt != null) ...[
                        Center(
                          child: Text(
                            "Last updated: ${formatDateSnippet(widget.p.updatedAt)}",
                            style: TextStyle(
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                              fontSize: 12,
                              fontFamily: "Saira",
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],

                      // Order Button
                      if (!widget.asArtisan) ...[
                        ElevatedButton(
                          onPressed: () => _launchURL(widget.a.instagram),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 60),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const ImageIcon(
                                AssetImage('assets/icons/icons8-instagram-50.png'),
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              const Text(
                                "REQUEST TO ORDER",
                                style: TextStyle(letterSpacing: 1.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 40),
                      ],
                    ]
                )
            ),
          ],
        ),
      )
    );
  }
}

class FullScreenImage extends StatelessWidget {
  final String imageUrl;

  const FullScreenImage({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Hero(
                tag: imageUrl,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(
                      child: SizedBox(
                        height: 100,
                        width: 100,
                        child: RepaintBoundary(
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: Lottie.asset(
                              'assets/animations/progressloading.json',
                              key: const ValueKey('full_screen_loading'),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white54,
                      size: 64,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.5),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
