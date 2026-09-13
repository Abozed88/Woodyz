import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:woodyz/features/auth/presentation/widgets/home_widgets.dart';
import 'package:woodyz/features/auth/presentation/providers/auth_provider.dart';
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
    setState(() => isLoading = true);

    List<Product> newItems = await ProductsProvider().fetchData(
        page, limit, widget.category, widget.query, widget.artisan?.id,
        minPrice: widget.minPrice,
        maxPrice: widget.maxPrice,
        location: widget.location,
        country: widget.country ?? (widget.c?.country ?? widget.artisan?.country),
        includeUnavailable: widget.artisan != null);
    if (mounted) {
      if (newItems.isEmpty) {
        setState(() {
          continueLoading = false;
          isLoading = false;
          if(timesLoaded == 1){
            noProducts = true;
          }
        });
        return;
      }
      setState(() {
        page++;
        items.addAll(newItems);
        isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return !noProducts ?
      Column(
      children: [
        Products(scrollController: _scrollController, items: items, u: widget.c, a: widget.artisan,),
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
