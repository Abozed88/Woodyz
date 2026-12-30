import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'package:woodyz/core/errors/error_handler.dart';
import 'package:woodyz/features/auth/domain/entities/auth_entities.dart';

export 'package:woodyz/features/auth/domain/entities/auth_entities.dart';

final supabase = sb.Supabase.instance.client;

class AuthService {
  String? _lastError;

  /// Friendly message describing the most recent failure, if any.
  String? get lastError => _lastError;

  Future<User?> login({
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
        return null;
      }

      final profileData = await supabase
          .from('profiles')
          .select('*, artisans(*)')
          .eq('id', user.id)
          .single();

      if (profileData['role'] == 'artisan') {
        return Artisan.fromJson(profileData);
      }
      return User.fromJson(profileData);
    } catch (e) {
      debugPrint('Login error: $e');
      _lastError = friendlyErrorMessage(
        e,
        fallback:
            'Unable to log in. Please check your email and password and try again.',
      );
      return null;
    }
  }

  Future<String> uploadAvatar(File image, String userId) async {
    try {
      final path = image.path;
      final fileExt = path.contains('.')
          ? path.split('.').last.toLowerCase()
          : 'jpg';
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.$fileExt';
      final filePath = '$userId/$fileName';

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

  String? _objectPathFromAvatarUrl(String? url) {
    if (url == null || url.isEmpty) return null;
    try {
      final uri = Uri.parse(url);
      final pathSegments = uri.pathSegments
          .map((segment) => Uri.decodeComponent(segment))
          .toList();
      // The path in a Supabase storage URL is usually:
      // /storage/v1/object/public/avatars/<userId>/<fileName>
      final avatarsIndex = pathSegments.indexOf('avatars');
      if (avatarsIndex == -1 || avatarsIndex >= pathSegments.length - 1) {
        return null;
      }
      return pathSegments.sublist(avatarsIndex + 1).join('/');
    } catch (e) {
      debugPrint('Failed to parse avatar URL: $e');
      return null;
    }
  }

  /// Removes a single avatar object from the `avatars` bucket.
  /// Never throws: storage cleanup should not block callers.
  Future<void> deleteAvatarByUrl(String? url) async {
    final objectPath = _objectPathFromAvatarUrl(url);
    if (objectPath == null || objectPath.isEmpty) return;
    try {
      await supabase.storage.from('avatars').remove([objectPath]);
    } catch (e) {
      debugPrint('Failed to delete avatar file: $e');
    }
  }

  /// Removes every avatar stored under the user's `<userId>/` folder.
  /// Never throws: storage cleanup should not block callers.
  Future<void> deleteUserAvatars(String userId) async {
    if (userId.isEmpty) return;
    try {
      final files = await supabase.storage.from('avatars').list(path: userId);
      if (files.isEmpty) return;
      final paths = files
          .map((file) => '$userId/${file.name}')
          .where((path) => path.isNotEmpty)
          .toList();
      if (paths.isEmpty) return;
      await supabase.storage.from('avatars').remove(paths);
    } catch (e) {
      debugPrint('Failed to delete user avatars: $e');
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
    bool createdAuthUser = false;
    String? createdUserId;
    String? uploadedAvatarUrl;
    try {
      final normalizedUsername = profileData.username.trim();
      profileData.username = normalizedUsername;

      // Check username availability BEFORE creating auth.users so we don't
      // leave behind an orphaned Auth account on duplicate username.
      try {
        final existingUsername = await supabase
            .from('profiles')
            .select('id')
            .eq('username', normalizedUsername)
            .maybeSingle();
        if (existingUsername != null) {
          _lastError =
              'This username is already taken. Please choose a different username.';
          return null;
        }
      } catch (checkError) {
        debugPrint('Username availability check skipped: $checkError');
      }

      final authResponse = await supabase.auth.signUp(
        email: email,
        password: password,
      );

      final authUser = authResponse.user;
      if (authUser == null) {
        _lastError = 'Unable to create your account. Please try again later.';
        return null;
      }

      if (authResponse.session == null) {
        _lastError =
            'Please confirm your email address before completing your profile, then log in.';
        return null;
      }
      createdAuthUser = true;
      createdUserId = authUser.id;

      final newUser = profileData;
      newUser.id = authUser.id;
      if (newUser.role == 'artisan' && artisanData != null) {
        final bio = artisanData['bio']?.toString().trim();
        if (bio != null && bio.isNotEmpty) {
          newUser.bio = bio;
        }
      }

      String? avatarUrl;
      if (avatarFile != null) {
        avatarUrl = await uploadAvatar(avatarFile, authUser.id);
        uploadedAvatarUrl = avatarUrl;
      }
      newUser.avatarUrl = avatarUrl;

      // Insert into profiles
      await supabase.from('profiles').insert(newUser.toProfileJson());

      // If artisan, insert into artisans table
      if (newUser.role == 'artisan' && artisanData != null) {
        final fullArtisanData = {
          ...artisanData,
          'id': newUser.id,
        };
        try {
          await supabase.from('artisans').insert(fullArtisanData);
        } catch (artisanError) {
          debugPrint('Artisan row insert failed: $artisanError');
          // Attempt to clean up profile row so user is not stuck with a broken role
          try {
            await supabase.from('profiles').delete().eq('id', newUser.id);
          } catch (_) {}
          rethrow;
        }
        return Artisan.fromJson({
          ...newUser.toJson(),
          'artisans': fullArtisanData,
        });
      }

      return newUser;
    } catch (e) {
      debugPrint('Signup error: $e');
      // Roll back an avatar that may have been uploaded before the failure.
      await deleteAvatarByUrl(uploadedAvatarUrl);
      if (createdUserId != null) {
        await deleteUserAvatars(createdUserId);
      }
      if (createdAuthUser) {
        // Roll back the newly created auth.users row so the user isn't stuck
        // with "User already registered" when retrying.
        try {
          await supabase.rpc('delete_user');
        } catch (rollbackError) {
          debugPrint('Signup auth rollback failed: $rollbackError');
        }
        try {
          await supabase.auth.signOut(scope: sb.SignOutScope.local);
        } catch (_) {}
      }
      _lastError = friendlyErrorMessage(
        e,
        fallback: 'Unable to sign up. Please try again later.',
      );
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
        final List<String> skillsList = value
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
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
          await deleteAvatarByUrl(oldUrl);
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
      // Best-effort storage cleanup before removing the account row.
      try {
        final userId = supabase.auth.currentUser?.id;
        if (userId != null && userId.isNotEmpty) {
          final profile = await supabase
              .from('profiles')
              .select('avatar_url')
              .eq('id', userId)
              .maybeSingle();
          final avatarUrl = profile?['avatar_url'];
          if (avatarUrl is String) {
            await deleteAvatarByUrl(avatarUrl);
          }
          await deleteUserAvatars(userId);
        }
      } catch (cleanupError) {
        debugPrint('Avatar cleanup before account deletion failed: $cleanupError');
      }

      await supabase.rpc('delete_user');
      try {
        await supabase.auth.signOut(scope: sb.SignOutScope.local);
      } catch (signOutError) {
        debugPrint('Local sign out after delete error: $signOutError');
      }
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
