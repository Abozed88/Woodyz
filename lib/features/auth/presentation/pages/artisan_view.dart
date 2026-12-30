import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/presentation/widgets/profile_widgets.dart';
import 'package:woodyz/features/auth/data/auth_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:woodyz/features/products/presentation/providers/products_provider.dart';
import 'package:woodyz/features/auth/presentation/pages/details.dart';
import 'package:woodyz/features/auth/presentation/widgets/report_dialog.dart';

class ArtisanView extends StatelessWidget {
  final Artisan artisan;
  final List<Product> items;
  final Customer? u;
  const ArtisanView({super.key, required this.artisan, required this.items, this.u});

  Future<void> _launchURL(BuildContext context, String? username) async {
    final value = username?.trim() ?? '';
    if (value.isEmpty) {
      showAppMessage(
        context,
        "This artisan hasn't shared an Instagram username yet.",
      );
      return;
    }

    final Uri? url = Uri.tryParse(
      "https://instagram.com/${Uri.encodeComponent(value)}",
    );
    if (url == null) {
      showAppMessage(context, 'Unable to open this Instagram link.');
      return;
    }

    try {
      if (await canLaunchUrl(url)) {
        final launched =
            await launchUrl(url, mode: LaunchMode.externalApplication);
        if (!launched && context.mounted) {
          showAppMessage(
            context,
            'Unable to open Instagram. Please try again.',
          );
        }
      } else if (context.mounted) {
        showAppMessage(
          context,
          'Unable to open Instagram. Please make sure Instagram or a browser is installed.',
        );
      }
    } catch (e) {
      debugPrint('Launch Instagram error: $e');
      if (context.mounted) {
        showAppMessage(
          context,
          'Unable to open Instagram. Please try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    double width = MediaQuery.of(context).size.width;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(10.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios_new, color: theme.colorScheme.primary, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                    if (u != null && u!.role == 'customer' && u!.id.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.report_problem_outlined, color: Colors.redAccent),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => ReportDialog(
                              reporterId: u!.id,
                              reportedId: artisan.id,
                              type: 'artisan',
                            ),
                          );
                        },
                      ),
                    SizedBox(width: 15,)
                  ],
                ),
              ),
              Center(
                child: Column(
                  children: [
                    PImage(imageUrl: artisan.avatarUrl),
                    const SizedBox(height: 10),
                    Text(artisan.fullName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 25)),
                    Text("Artisan", style: TextStyle(color: theme.colorScheme.primary, fontFamily: "Saira")),
                    const SizedBox(height: 30), 
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Bio", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: theme.colorScheme.primary, fontFamily: "Saira")),
                    Text(artisan.bio ?? "No bio provided.", style: TextStyle(fontSize: 15, color: theme.colorScheme.onSurface.withValues(alpha: 0.7), fontFamily: "Saira")),
                    const SizedBox(height: 15),
                    Text("Address", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: theme.colorScheme.primary, fontFamily: "Saira")),
                    Text(artisan.address ?? artisan.location, style: TextStyle(fontSize: 15, color: theme.colorScheme.onSurface.withValues(alpha: 0.7), fontFamily: "Saira")),
                    const SizedBox(height: 15),
                    Text("Skills", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: theme.colorScheme.primary, fontFamily: "Saira")),
                    Wrap(
                      spacing: 8,
                      children: artisan.skills.map((skill) => Chip(
                        label: Text(skill, style: const TextStyle(fontSize: 12)),
                        backgroundColor: theme.colorScheme.surface,
                        side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.3)),
                      )).toList(),
                    ),
                    const SizedBox(height: 40),
                    Center(
                      child: SizedBox(
                        height: 60,
                        width: width * 0.9,
                        child: TextButton.icon(
                          label: const Text("CONTACT VIA INSTAGRAM", style: TextStyle(fontSize: 18, fontFamily: "Saira")), 
                          onPressed: () {
                            _launchURL(context, artisan.instagram);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: theme.colorScheme.onPrimary,
                          ),
                          icon: const ImageIcon(
                            AssetImage('assets/icons/icons8-instagram-50.png'),
                            size: 30,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    const Text("Products", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22, fontFamily: "Saira")),
                    items.isEmpty ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: Text("No products found", style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.5), fontSize: 18, fontFamily: "Saira"))),
                    ) :
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 250,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 0.72,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return InkWell(
                          onTap: () async {
                            bool isSaved = false;
                            if (u != null && item.id != null) {
                              final provider = ProductsProvider();
                              try {
                                isSaved = await provider.isProductSaved(
                                  item.id!,
                                  u!.id,
                                );
                              } catch (e) {
                                debugPrint('Check saved state error: $e');
                              }
                            }
                            if (!context.mounted) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder:(context) => Details(p: item,a: artisan, u: u,alreadySaved: isSaved,),),
                            );
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
                              ),
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: item.imageUrl != null
                                            ? CachedNetworkImage(
                                                imageUrl: item.imageUrl!,
                                                fit: BoxFit.cover,
                                                errorWidget: (context, url, error) => Container(
                                                  color: theme.colorScheme.surface,
                                                  child: const Icon(Icons.broken_image, size: 40),
                                                ),
                                              )
                                            : Container(color: theme.colorScheme.surface, child: const Icon(Icons.image, size: 40)),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.all(8.0),
                                          child: Text(
                                            item.title,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              fontFamily: "Saira"
                                            ),
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ]
                                  )
                              )
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 40,)
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
