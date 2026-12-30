import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/presentation/widgets/home_widgets.dart';
import 'package:woodyz/features/auth/data/auth_service.dart';
import 'package:woodyz/features/products/presentation/providers/products_provider.dart';

class Homescreen extends StatefulWidget {
  final Customer? c;
  final Artisan? artisan;
  final String category;
  final String? query;
  final double? minPrice;
  final double? maxPrice;
  final String? location;
  final String? country;
  final PageController? pageController;
  const Homescreen({super.key,this.c, this.artisan,this.category = "all", this.query, this.minPrice, this.maxPrice, this.location, this.country, this.pageController});

  @override
  State<Homescreen> createState() => _HomescreenState();
}

class _HomescreenState extends State<Homescreen> {
  List<Product> items = [];
  bool isLoading = false;
  bool continueLoading = true;
  bool noProducts = false;
  String? _error;
  int timesLoaded = 0;
  int page = 0;
  final int limit = 20;
  final ScrollController _scrollController = ScrollController();


  @override
  void initState() {
    super.initState();
    _loadMore();
    timesLoaded++;
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200 && continueLoading) {
        _loadMore();
        timesLoaded++;
      }
    });
  }

  Future<void> _loadMore() async {
    if (isLoading) return;
    setState(() {
      isLoading = true;
      if (items.isEmpty) _error = null;
    });

    final provider = ProductsProvider();
    try {
      List<Product> newItems = await provider.fetchData(
          page, limit, widget.category, widget.query, widget.artisan?.id,
          minPrice: widget.minPrice,
          maxPrice: widget.maxPrice,
          location: widget.location,
          country: widget.artisan != null
              ? null
              : (widget.country ?? widget.c?.country),
          includeUnavailable: widget.artisan != null);
      if (!mounted) return;
      if (newItems.isEmpty) {
        setState(() {
          continueLoading = false;
          isLoading = false;
          if (page == 0 && items.isEmpty) {
            noProducts = true;
          }
        });
        return;
      }
      setState(() {
        page++;
        items.addAll(newItems);
        isLoading = false;
        _error = null;
      });
    } catch (e) {
      debugPrint('Load products error: $e');
      if (!mounted) return;
      final message = provider.lastError ??
          friendlyErrorMessage(
            e,
            fallback: 'Unable to load products. Please try again.',
          );
      setState(() {
        isLoading = false;
        if (items.isEmpty) _error = message;
      });
      if (items.isNotEmpty) {
        showAppMessage(context, message);
      }
    }
  }

  Future<void> _refresh() async {
    setState(() {
      page = 0;
      items.clear();
      continueLoading = true;
      noProducts = false;
      _error = null;
      isLoading = false;
    });
    await _loadMore();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && items.isEmpty) {
      final theme = Theme.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 56,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  fontSize: 16,
                  fontFamily: "Saira",
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _error = null;
                    noProducts = false;
                    continueLoading = true;
                  });
                  _loadMore();
                },
                child: const Text("TRY AGAIN"),
              ),
            ],
          ),
        ),
      );
    }

    return !noProducts ?
      RefreshIndicator(
        onRefresh: _refresh,
        child: Column(
        children: [
          Products(
            scrollController: _scrollController,
            items: items,
            u: widget.c,
            a: widget.artisan,
            onProductChanged: _refresh,
          ),
          if (isLoading)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Center(
                child: SizedBox(
                  height: 60,
                  width: 60,
                  child: RepaintBoundary(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Lottie.asset(
                        'assets/animations/progressloading.json',
                        key: const ValueKey('loading_lottie'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      ):
        Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 90,
                    width: 90,
                    child: RepaintBoundary(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: Lottie.asset(
                          'assets/animations/No data found.json',
                          key: const ValueKey('no_data_lottie'),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    "No products found",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
                      fontSize: 20,
                      fontFamily: "Saira",
                    ),
                  ),
                ],
              ),
              widget.artisan != null?
              ElevatedButton(
                onPressed: () => widget.pageController?.animateToPage(
                  1,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                ),
                child: Text('create my first product')
              )
              :SizedBox(width: 1,)
            ],
          ),
        );
  }
}
