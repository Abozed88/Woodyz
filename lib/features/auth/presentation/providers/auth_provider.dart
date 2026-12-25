import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import 'dart:io';

import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/domain/entities/auth_entities.dart';
export 'package:woodyz/features/auth/domain/entities/auth_entities.dart';
import 'package:woodyz/features/home/presentation/pages/art_home.dart';
import 'package:woodyz/features/home/presentation/pages/cust_home.dart';

final supabase = sb.Supabase.instance.client;

class AuthProvider {
  final BuildContext context;
  String? _lastError;

  AuthProvider({required this.context});

  /// Friendly message describing the most recent failure, if any.
  String? get lastError => _lastError;

  void navigateBasedOnRole(User profile, {Map<String, dynamic>? extraData}) {
    if (profile.role == 'customer') {
      Customer c;
      if (profile is Customer) {
        c = profile;
      } else {
        c = Customer.fromProfile(profile);
      }
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (context) => Home(customer: c)));
    } else if (profile.role == 'artisan') {
      Artisan a;
      if (profile is Artisan) {
        a = profile;
      } else if (extraData != null) {
        a = Artisan.fromJson({...profile.toJson(), 'artisans': extraData});
      } else {
        a = Artisan.fromProfile(profile);
      }
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (context) => Arthome(artisan: a)));
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _lastError = null;
    try {
      final response = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = response.user;
      if (user == null) {
        _lastError =
            'Unable to log in. Please check your email and password and try again.';
        if (context.mounted) showAppMessage(context, _lastError!);
        return false;
      }

      final profileData = await supabase
          .from('profiles')
          .select('*, artisans(*)')
          .eq('id', user.id)
          .single();

      if (!context.mounted) return true;

      if (profileData['role'] == 'artisan') {
        final artisan = Artisan.fromJson(profileData);
        navigateBasedOnRole(artisan);
      } else {
        final profile = User.fromJson(profileData);
        navigateBasedOnRole(profile);
      }
      return true;
    } catch (e) {
      debugPrint('Login error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback:
            'Unable to log in. Please check your email and password and try again.',
      );
      if (context.mounted) showAppMessage(context, _lastError!);
      return false;
    }
  }

  Future<String> uploadAvatar(File image, String userId) async {
    try {
      final path = image.path;
      final fileExt = path.contains('.')
          ? path.split('.').last.toLowerCase()
          : 'jpg';
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.$fileExt';
      final filePath = fileName;

      final bytes = await image.readAsBytes();

      await supabase.storage.from('avatars').uploadBinary(
            filePath,
            bytes,
            fileOptions: sb.FileOptions(
              cacheControl: '3600',
              upsert: false,
              contentType: _getContentType(fileExt),
            ),
          );

      final String publicUrl =
          supabase.storage.from('avatars').getPublicUrl(filePath);
      return publicUrl;
    } catch (e) {
      debugPrint('Upload error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to upload your image. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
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

  Future<User?> signUp({
    required String email,
    required String password,
    required User profileData,
    File? avatarFile,
    Map<String, dynamic>? artisanData,
  }) async {
    _lastError = null;
    try {
      final authResponse = await supabase.auth.signUp(
        email: email,
        password: password,
      );

      final authUser = authResponse.user;
      if (authUser == null) {
        _lastError = 'Unable to create your account. Please try again later.';
        if (context.mounted) showAppMessage(context, _lastError!);
        return null;
      }

      String? avatarUrl;
      if (avatarFile != null) {
        avatarUrl = await uploadAvatar(avatarFile, authUser.id);
      }

      final newUser = profileData;
      newUser.id = authUser.id;
      newUser.avatarUrl = avatarUrl;

      // Insert into profiles
      await supabase.from('profiles').insert(newUser.toProfileJson());

      // If artisan, insert into artisans table
      if (newUser.role == 'artisan' && artisanData != null) {
        final fullArtisanData = {
          ...artisanData,
          'id': newUser.id,
        };
        await supabase.from('artisans').insert(fullArtisanData);

        if (context.mounted) {
          navigateBasedOnRole(newUser, extraData: fullArtisanData);
        }
      } else {
        if (context.mounted) {
          navigateBasedOnRole(newUser);
        }
      }

      return newUser;
    } catch (e) {
      debugPrint('Signup error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to sign up. Please try again later.',
      );
      if (context.mounted) showAppMessage(context, _lastError!);
      return null;
    }
  }

  Future<bool> signOut() async {
    _lastError = null;
    try {
      await supabase.auth.signOut();
      return true;
    } catch (e) {
      debugPrint('Sign out error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to log out. Please check your connection and try again.',
      );
      return false;
    }
  }

  Future<bool> updateUserField({
    required String userId,
    required String role,
    required String label,
    required String value,
  }) async {
    _lastError = null;
    try {
      final String field = label.toLowerCase();

      // Determine columns and tables based on label
      if (field == 'phone') {
        await supabase.from('profiles').update({'phone': value}).eq('id', userId);
      } else if (field == 'bio') {
        // Update both if artisan
        await supabase.from('profiles').update({'bio': value}).eq('id', userId);
        if (role == 'artisan') {
          await supabase.from('artisans').update({'bio': value}).eq('id', userId);
        }
      } else if (field == 'address') {
        if (role == 'artisan') {
          await supabase.from('artisans').update({'address': value}).eq('id', userId);
        } else {
          await supabase.from('profiles').update({'address': value}).eq('id', userId);
        }
      } else if (field == 'location') {
        await supabase.from('profiles').update({'location': value}).eq('id', userId);
      } else if (field == 'country') {
        await supabase.from('profiles').update({'country': value}).eq('id', userId);
        // Also update all artisan's products country if they are an artisan
        if (role == 'artisan') {
          await supabase.from('products').update({'country': value}).eq('artisan_id', userId);
        }
      } else if (field == 'skills' && role == 'artisan') {
        // Assume skills is a comma separated string when editing
        final List<String> skillsList = value.split(',').map((s) => s.trim()).toList();
        await supabase.from('artisans').update({'skills': skillsList}).eq('id', userId);
      } else if (field == 'instagram') {
        await supabase.from('artisans').update({'insta_username': value}).eq('id', userId);
      } else {
        _lastError = 'This profile field cannot be updated.';
        return false;
      }
      return true;
    } catch (e) {
      debugPrint("Update error: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to update $label. Please try again.',
      );
      return false;
    }
  }

  Future<String?> updateAvatar(File image, String userId) async {
    _lastError = null;
    try {
      // 1. Get current avatar URL to delete later
      final profile = await supabase
          .from('profiles')
          .select('avatar_url')
          .eq('id', userId)
          .single();

      final String? oldUrl = profile['avatar_url'];

      // 2. Upload new avatar
      final url = await uploadAvatar(image, userId);

      if (url.isNotEmpty) {
        // 3. Update profile with new URL
        await supabase.from('profiles').update({'avatar_url': url}).eq('id', userId);

        // 4. Delete old avatar from storage if it exists
        if (oldUrl != null && oldUrl.isNotEmpty) {
          try {
            final Uri uri = Uri.parse(oldUrl);
            final List<String> pathSegments = uri.pathSegments;
            // The path in Supabase storage URL is usually: /storage/v1/object/public/bucket/path
            // So if pathSegments contains 'avatars', the next segment is the filename
            final int avatarsIndex = pathSegments.indexOf('avatars');
            if (avatarsIndex != -1 && avatarsIndex < pathSegments.length - 1) {
              final String oldFileName = pathSegments.last;
              await supabase.storage.from('avatars').remove([oldFileName]);
            }
          } catch (e) {
            debugPrint("Failed to delete old avatar file: $e");
            // Don't rethrow, the update was successful
          }
        }

        return url;
      }
      _lastError = 'Unable to update profile image. Please try again.';
      return null;
    } catch (e) {
      debugPrint("Update avatar error: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to update profile image. Please try again.',
      );
      return null;
    }
  }

  Future<bool> resetPassword(String email) async {
    _lastError = null;
    try {
      await supabase.auth.resetPasswordForEmail(
        email,
        redirectTo: 'io.supabase.woodyz://login-callback',
      );
      return true;
    } catch (e) {
      debugPrint("Reset password error: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to send the password reset link. Please try again.',
      );
      return false;
    }
  }

  Future<bool> updatePassword(String newPassword) async {
    _lastError = null;
    try {
      await supabase.auth.updateUser(sb.UserAttributes(password: newPassword));
      return true;
    } catch (e) {
      debugPrint("Update password error: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to update your password. Please try again.',
      );
      return false;
    }
  }

  // --- Account Deletion ---
  Future<bool> deleteAccount() async {
    _lastError = null;
    try {
      await supabase.rpc('delete_user');
      await signOut();
      return true;
    } catch (e) {
      debugPrint("Delete account error: $e");
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to delete your account. Please try again later.',
      );
      return false;
    }
  }

  // --- MFA (2FA) Support ---
  Future<sb.AuthMFAEnrollResponse> enrollMFA() async {
    _lastError = null;
    try {
      return await supabase.auth.mfa.enroll(factorType: sb.FactorType.totp);
    } catch (e) {
      debugPrint('Enroll MFA error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to start two-factor authentication setup. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<void> verifyMFA(String factorId, String code) async {
    _lastError = null;
    try {
      await supabase.auth.mfa.challengeAndVerify(
        factorId: factorId,
        code: code,
      );
    } catch (e) {
      debugPrint('Verify MFA error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to verify the code. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<void> unenrollMFA(String factorId) async {
    _lastError = null;
    try {
      await supabase.auth.mfa.unenroll(factorId);
    } catch (e) {
      debugPrint('Unenroll MFA error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to turn off two-factor authentication. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<List<sb.Factor>> getMFAFactors() async {
    _lastError = null;
    try {
      final res = await supabase.auth.mfa.listFactors();
      return res.all
          .where((factor) => factor.status == sb.FactorStatus.verified)
          .toList();
    } catch (e) {
      debugPrint('Load MFA factors error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to load your security settings. Please try again.',
      );
      throw UserFacingException(_lastError!, cause: e);
    }
  }

  Future<bool> isMFAEnabled() async {
    final factors = await getMFAFactors();
    return factors.any((f) => f.status == sb.FactorStatus.verified);
  }
}
