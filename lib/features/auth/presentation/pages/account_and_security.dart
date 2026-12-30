import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/core/utils/date_snippet.dart';
import 'package:woodyz/features/auth/data/auth_service.dart';
import 'package:woodyz/features/auth/presentation/pages/change_password.dart';
import 'package:woodyz/features/auth/presentation/pages/login.dart';
import 'package:qr_flutter/qr_flutter.dart';

class AccountSecurity extends StatefulWidget {
  const AccountSecurity({super.key});

  @override
  State<AccountSecurity> createState() => _AccountSecurityState();
}

class _AccountSecurityState extends State<AccountSecurity> {
  bool _twoFactorEnabled = false;
  String? _mfaFactorId;
  bool _isLoadingSettings = false;
  bool _isToggling2FA = false;
  bool _isDeletingAccount = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    if (_isLoadingSettings) return;
    setState(() => _isLoadingSettings = true);

    final authProv = AuthService();
    try {
      final factors = await authProv.getMFAFactors();
      if (!mounted) return;

      setState(() {
        _twoFactorEnabled = factors.isNotEmpty;
        _mfaFactorId =
            factors.isNotEmpty ? factors.first.id : null;
      });
    } catch (e) {
      debugPrint('Load security settings error: $e');
      if (mounted) {
        showAppMessage(
          context,
          authProv.lastError ??
              friendlyErrorMessage(
                e,
                fallback:
                    'Unable to load your security settings. Please try again.',
              ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingSettings = false);
    }
  }

  Future<void> _toggle2FA(bool enabled) async {
    if (_isToggling2FA) return;

    if (enabled) {
      await _showMFADialog();
      return;
    }

    final factorId = _mfaFactorId;
    if (factorId == null) {
      if (mounted) {
        showAppMessage(context, 'Two-factor authentication is not active.');
      }
      return;
    }

    setState(() => _isToggling2FA = true);
    final authProv = AuthService();
    try {
      await authProv.unenrollMFA(factorId);
      if (!mounted) return;

      setState(() {
        _twoFactorEnabled = false;
        _mfaFactorId = null;
      });
      showAppMessage(context, "Two-Factor Authentication disabled.");
    } catch (e) {
      debugPrint('Disable 2FA error: $e');
      if (mounted) {
        showAppMessage(
          context,
          authProv.lastError ??
              friendlyErrorMessage(
                e,
                fallback:
                    'Unable to disable two-factor authentication. Please try again.',
              ),
        );
      }
    } finally {
      if (mounted) setState(() => _isToggling2FA = false);
    }
  }

  Future<void> _showMFADialog() async {
    final authProv = AuthService();
    AuthMFAEnrollResponse? response;
    try {
      response = await authProv.enrollMFA();
    } catch (e) {
      debugPrint('Enroll MFA error: $e');
      if (mounted) {
        showAppMessage(
          context,
          authProv.lastError ??
              friendlyErrorMessage(
                e,
                fallback:
                    'Unable to start two-factor authentication setup. Please try again.',
              ),
        );
      }
      return;
    }

    if (!mounted) return;

    final res = response;
    final qrData = res.totp?.uri;
    final factorId = res.id;
    final codeController = TextEditingController();

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text("Setup 2FA", style: TextStyle(fontFamily: "Saira", fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Scan this QR code with an authenticator app (like Google Authenticator).", style: TextStyle(fontSize: 13)),
                  const SizedBox(height: 20),
                  if (qrData != null && qrData.isNotEmpty)
                    SizedBox(
                      height: 180,
                      width: 180,
                      child: QrImageView(data: qrData, version: QrVersions.auto),
                    )
                  else
                    const Text(
                      "QR code is unavailable right now. Please cancel and try again.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                      ),
                    ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: codeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: "Enter 6-digit code",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  try {
                    await authProv.unenrollMFA(factorId);
                  } catch (_) {}
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                },
                child: const Text("CANCEL"),
              ),
              ElevatedButton(
                onPressed: () async {
                  final code = codeController.text.trim();
                  if (code.isEmpty) {
                    showAppMessage(
                      context,
                      'Please enter the code from your authenticator app.',
                    );
                    return;
                  }

                  try {
                    await authProv.verifyMFA(factorId, code);
                    if (mounted) {
                      setState(() {
                        _twoFactorEnabled = true;
                        _mfaFactorId = factorId;
                      });
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                      showAppMessage(
                        this.context,
                        "2FA enabled successfully!",
                      );
                    }
                  } catch (e) {
                    debugPrint('Verify MFA error: $e');
                    if (dialogContext.mounted) {
                      showAppMessage(
                        dialogContext,
                        authProv.lastError ??
                            friendlyErrorMessage(
                              e,
                              fallback: 'Invalid code. Please try again.',
                            ),
                      );
                    }
                  }
                },
                child: const Text("VERIFY"),
              ),
            ],
          );
        }
      ),
    );
    codeController.dispose();
  }

  void _showDeleteAccountDialog() {
    final theme = Theme.of(context);
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          title: const Text(
            "Delete Account", 
            style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent),
          ),
          content: const Text(
            "This action is permanent and cannot be undone. All your data, saved products, and profile information will be deleted.",
            style: TextStyle(fontFamily: "Saira"),
          ),
          actions: [
            TextButton(
              onPressed: _isDeletingAccount ? null : () => Navigator.pop(dialogContext),
              child: Text("CANCEL", style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6))),
            ),
            ElevatedButton(
              onPressed: _isDeletingAccount
                  ? null
                  : () async {
                      setDialogState(() => _isDeletingAccount = true);
                      final authProv = AuthService();
                      try {
                        final success = await authProv.deleteAccount();
                        if (!mounted || !dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        if (success) {
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (context) => const Login()),
                            (route) => false,
                          );
                          messenger?.showSnackBar(
                            const SnackBar(
                              content: Text("Account deleted successfully."),
                            ),
                          );
                        } else {
                          showAppMessage(
                            context,
                            authProv.lastError ??
                                "Unable to delete account. Please try again later.",
                          );
                        }
                      } catch (e) {
                        debugPrint('Delete account error: $e');
                        if (mounted) {
                          showAppError(
                            context,
                            e,
                            fallback:
                                "Unable to delete account. Please try again later.",
                          );
                        }
                      } finally {
                        _isDeletingAccount = false;
                        if (dialogContext.mounted) {
                          setDialogState(() {});
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
              child: _isDeletingAccount
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text("DELETE PERMANENTLY"),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = supabase.auth.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Account & Security", style: TextStyle(fontFamily: "Saira", fontWeight: FontWeight.bold)),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_isLoadingSettings)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: LinearProgressIndicator(),
              ),
            _buildSectionTitle("Personal Info"),
            _buildInfoTile(Icons.email_outlined, "Email", user?.email ?? "N/A"),
            _buildInfoTile(Icons.badge_outlined, "User ID", user?.id ?? "N/A"),
            
            const SizedBox(height: 32),
            _buildSectionTitle("Security"),
            Material(
              color: Colors.transparent,
              child: _buildListTile(
                icon: Icons.lock_reset_outlined,
                title: "Change Password",
                subtitle: "Update your account password",
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const ChangePassword()),
                  );
                },
              ),
            ),
            Material(
              color: Colors.transparent,
              child: _buildSwitchTile(
                icon: Icons.verified_user_outlined,
                title: "Two-Factor Auth",
                value: _twoFactorEnabled,
                onChanged: _isToggling2FA ? (_) {} : _toggle2FA,
              ),
            ),

            const SizedBox(height: 32),
            _buildSectionTitle("Advanced"),
            Material(
              color: Colors.transparent,
              child: _buildListTile(
                icon: Icons.delete_forever_outlined,
                title: "Delete Account",
                titleColor: Colors.redAccent,
                onTap: _showDeleteAccountDialog,
              ),
            ),
            const SizedBox(height: 40),
            Center(
              child: Text(
                "Last Login: ${formatDateSnippet(user?.lastSignInAt, length: 16, fallback: 'Unknown')}",
                style: TextStyle(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  fontSize: 12,
                  fontFamily: "Saira",
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          fontSize: 16,
          letterSpacing: 1,
          fontFamily: "Saira",
        ),
      ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: Colors.grey),
      title: Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      subtitle: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
    );
  }

  Widget _buildListTile({
    required IconData icon, 
    required String title, 
    String? subtitle, 
    Color? titleColor,
    required VoidCallback onTap
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: titleColor ?? Theme.of(context).colorScheme.onSurface),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: "Saira",
          fontWeight: FontWeight.w600,
          color: titleColor
        )
      ),
      subtitle: subtitle != null ? Text(subtitle, style: const TextStyle(fontSize: 12)) : null,
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
    );
  }

  Widget _buildSwitchTile({
    required IconData icon, 
    required String title, 
    required bool value, 
    required ValueChanged<bool> onChanged
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(icon),
      title: Text(title, style: const TextStyle(fontFamily: "Saira", fontWeight: FontWeight.w600)),
      value: value,
      onChanged: onChanged,
      activeTrackColor: Theme.of(context).colorScheme.primary,
    );
  }
}
