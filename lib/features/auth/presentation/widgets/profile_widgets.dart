import 'package:flutter/material.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/presentation/pages/login.dart';
import 'package:woodyz/features/auth/data/auth_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:woodyz/features/auth/presentation/pages/account_and_security.dart';
import 'package:woodyz/features/auth/presentation/pages/help.dart';
import 'package:woodyz/features/auth/presentation/pages/about.dart';

class PImage extends StatelessWidget {
  final String? imageUrl;
  const PImage({super.key, this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Container(
      height: 140,
      width: 140,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: primaryColor,
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: 0.2),
            blurRadius: 20,
            spreadRadius: 2,
          )
        ]
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(70),
        child: imageUrl == null || imageUrl!.isEmpty
          ? Image.asset('assets/images/no-profile.jpg', fit: BoxFit.cover) 
          : CachedNetworkImage(
              imageUrl: imageUrl!,
              fit: BoxFit.cover,
              progressIndicatorBuilder: (context, url, downloadProgress) {
                return Center(
                  child: CircularProgressIndicator(
                    value: downloadProgress.progress,
                    color: primaryColor,
                  ),
                );
              },
              errorWidget: (context, url, error) {
                return Container(
                  color: theme.colorScheme.surface,
                  child: Icon(Icons.broken_image,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                      size: 40),
                );
              },
            ),
      ),
    );
  }
}

class Preferences extends StatelessWidget {
  const Preferences({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Text(
            "Account Settings",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
              fontFamily: "Saira",
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
        _buildListTile(
          context,
          icon: Icons.person_outline,
          title: "Account & Security",
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const AccountSecurity()));
          },
        ),
        _buildListTile(
          context,
          icon: Icons.help_outline,
          title: "Help & Support",
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const HelpPage()));
          },
        ),
        _buildListTile(
          context,
          icon: Icons.info_outline,
          title: "About Woodyz",
          onTap: () {
            Navigator.push(context, MaterialPageRoute(builder: (context) => const AboutPage()));
          },
        ),
        const SizedBox(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ElevatedButton(
            onPressed: () => _showLogoutDialog(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent.withValues(alpha: 0.1),
              foregroundColor: Colors.redAccent,
              elevation: 0,
              side: const BorderSide(color: Colors.redAccent, width: 1.5),
              minimumSize: const Size(double.infinity, 55),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.logout_rounded, size: 20),
                SizedBox(width: 12),
                Text("LOG OUT", style: TextStyle(letterSpacing: 1.5)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildListTile(BuildContext context, {required IconData icon, required String title, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.05)),
          ),
          child: Icon(icon, color: theme.colorScheme.primary, size: 22),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontFamily: "Saira",
            fontWeight: FontWeight.w500,
            color: theme.colorScheme.onSurface,
          ),
        ),
        trailing: Icon(Icons.chevron_right, color: theme.colorScheme.onSurface.withValues(alpha: 0.3)),
        onTap: onTap,
      ),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    final theme = Theme.of(context);
    final parentContext = context;
    
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        title: Text(
          "Log Out", 
          style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface),
        ),
        content: Text(
          "Are you sure you want to log out of your account?",
          style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text("CANCEL", style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
          ),
          TextButton(
            onPressed: () async {
              final authProv = AuthService();
              try {
                final success = await authProv.signOut();
                if (!parentContext.mounted) return;
                if (success) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  Navigator.pushAndRemoveUntil(
                    parentContext,
                    MaterialPageRoute(builder: (context) => const Login()),
                    (route) => false,
                  );
                } else {
                  showAppMessage(
                    parentContext,
                    authProv.lastError ??
                        'Unable to log out. Please check your connection and try again.',
                  );
                }
              } catch (e) {
                debugPrint('Log out error: $e');
                if (parentContext.mounted) {
                  showAppError(
                    parentContext,
                    e,
                    fallback:
                        'Unable to log out. Please check your connection and try again.',
                  );
                }
              }
            },
            child: const Text("LOG OUT", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
