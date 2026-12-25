import 'package:flutter/material.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/presentation/pages/details.dart';
import 'package:woodyz/features/auth/presentation/providers/auth_provider.dart';
import 'package:woodyz/features/products/presentation/providers/products_provider.dart';

class Products extends StatelessWidget {
  final ScrollController scrollController;
  final List<Product> items;
  final Customer? u;
  final Artisan? a;

  const Products({
    super.key,
    required this.scrollController,
    required this.items,
    this.u,
    this.a,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    
    return Expanded(
      child: GridView.builder(
        controller: scrollController,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 250,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.68, // Fixed overflow by providing more height
        ),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return InkWell(
            onTap: () async {
              if (u == null) {
                final artisan = a;
                if (artisan == null) {
                  showAppMessage(
                    context,
                    'Unable to open this product right now. Please try again.',
                  );
                  return;
                }
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => Details(
                      p: item,
                      a: artisan,
                      u: null,
                      alreadySaved: false,
                      asArtisan: true,
                    ),
                  ),
                );
              } else {
                final provider = ProductsProvider();
                try {
                  final artisan = await provider.fetchArtisanData(
                    item.artisanId,
                  );
                  if (!context.mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => Details(
                        p: item,
                        a: artisan,
                        u: u,
                        alreadySaved: false,
                      ),
                    ),
                  );
                } catch (e) {
                  debugPrint('Open product details error: $e');
                  if (context.mounted) {
                    showAppMessage(
                      context,
                      provider.lastError ??
                          friendlyErrorMessage(
                            e,
                            fallback:
                                'Unable to load artisan details. Please try again.',
                          ),
                    );
                  }
                }
              }
            },
            borderRadius: BorderRadius.circular(16),
            child: Opacity(
              opacity: item.status == ProductStatus.unavailable ? 0.6 : 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: isLight ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ] : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    )
                  ],
                  border: Border.all(
                    color: item.status == ProductStatus.unavailable
                      ? Colors.redAccent.withValues(alpha: 0.5)
                      : (isLight 
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
                        : theme.colorScheme.onSurface.withValues(alpha: 0.05)),
                    width: item.status == ProductStatus.unavailable ? 2 : 1,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Stack(
                        children: [
                          AspectRatio(
                            aspectRatio: 1, // Keep images square in the grid
                            child: item.imageUrl != null
                                ? Image.network(
                                    item.imageUrl!,
                                    fit: BoxFit.cover,
                                    loadingBuilder:
                                        (context, child, loadingProgress) {
                                          if (loadingProgress == null) return child;
                                          return Center(
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              value:
                                                  loadingProgress
                                                          .expectedTotalBytes !=
                                                      null
                                                  ? loadingProgress
                                                            .cumulativeBytesLoaded /
                                                        loadingProgress
                                                            .expectedTotalBytes!
                                                  : null,
                                              color: theme.colorScheme.primary,
                                            ),
                                          );
                                        },
                                    errorBuilder: (context, error, stackTrace) =>
                                        Container(
                                          color: theme.colorScheme.surface,
                                          child: Icon(
                                            Icons.broken_image_outlined,
                                            color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                                            size: 32,
                                          ),
                                        ),
                                  )
                                : Container(
                                    color: theme.colorScheme.surface,
                                    child: Icon(
                                      Icons.image_outlined,
                                      color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                                      size: 32,
                                    ),
                                  ),
                          ),
                          if (item.status == ProductStatus.unavailable)
                            Positioned(
                              top: 8,
                              left: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.redAccent.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  "HIDDEN FROM CUSTOMERS",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: "Saira",
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(
                                  color: theme.colorScheme.onSurface,
                                  fontFamily: "Saira",
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  height: 1.2,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "\$${item.price.toStringAsFixed(2)}",
                                style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  fontFamily: "Saira",
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
