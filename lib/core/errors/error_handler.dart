import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

const String noInternetMessage =
    'No internet connection. Please check your connection and try again.';
const String timeoutMessage =
    'The request timed out. Please check your connection and try again.';
const String connectionProblemMessage =
    'Unable to connect. Please check your internet connection and try again.';
const String serverProblemMessage =
    'Something went wrong on our end. Please try again in a moment.';

/// An error whose [message] is safe to show directly to the user.
class UserFacingException implements Exception {
  final String message;
  final Object? cause;

  const UserFacingException(this.message, {this.cause});

  @override
  String toString() => message;
}

/// Converts any error thrown by an API, file operation, or plugin into a
/// clear, user-friendly message. Raw exception details are never returned.
String friendlyErrorMessage(
  Object? error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  if (error == null) return fallback;

  if (error is UserFacingException) {
    if (error.cause != null) {
      return friendlyErrorMessage(error.cause, fallback: fallback);
    }
    return error.message;
  }

  if (error is SocketException ||
      error is HandshakeException ||
      error is HttpException ||
      error is TlsException) {
    return noInternetMessage;
  }

  if (error is TimeoutException) {
    return timeoutMessage;
  }

  if (error is sb.AuthRetryableFetchException) {
    return connectionProblemMessage;
  }

  if (error is sb.AuthApiException) {
    final mapped = _mapAuthException(
      error.code,
      error.statusCode,
      error.message,
    );
    if (mapped != null) return mapped;
  }

  if (error is sb.AuthException) {
    final mapped = _mapAuthException(
      error.code,
      error.statusCode,
      error.message,
    );
    if (mapped != null) return mapped;
  }

  if (error is sb.PostgrestException) {
    final mapped = _mapPostgrestException(error);
    if (mapped != null) return mapped;
  }

  if (error is sb.StorageException) {
    return _mapStorageException(error);
  }

  if (error is FileSystemException) {
    return "We couldn't read the selected file. Please choose it again and retry.";
  }

  if (error is PlatformException) {
    final text = '${error.code} ${error.message ?? ''}'.toLowerCase();
    if (text.contains('photo') ||
        text.contains('gallery') ||
        text.contains('camera') ||
        text.contains('permission') ||
        text.contains('access')) {
      return 'Please allow photo access in your device settings and try again.';
    }
    return 'Something went wrong on your device. Please try again.';
  }

  final description = error.toString().toLowerCase();
  if (_looksLikeOffline(description)) return noInternetMessage;
  if (description.contains('timeout') || description.contains('timed out')) {
    return timeoutMessage;
  }
  if (description.contains('socketexception') ||
      description.contains('clientexception') ||
      description.contains('failed host lookup') ||
      description.contains('connection') ||
      description.contains('network')) {
    return connectionProblemMessage;
  }

  return fallback;
}

String? _mapAuthException(String? code, String? statusCode, String message) {
  final normalizedCode = (code ?? '').toLowerCase();
  final normalizedMessage = message.toLowerCase();
  final status = int.tryParse(statusCode ?? '');

  if (normalizedCode == 'invalid_credentials' ||
      normalizedCode == 'invalid_login_credentials' ||
      normalizedCode == 'invalid_grant' ||
      normalizedMessage.contains('invalid login credentials') ||
      normalizedMessage.contains('invalid credentials')) {
    return 'Incorrect email or password. Please check your details and try again.';
  }

  if (normalizedCode == 'email_not_confirmed' ||
      normalizedMessage.contains('email not confirmed')) {
    return 'Please confirm your email address before logging in. Check your inbox for the confirmation link.';
  }

  if (normalizedCode == 'user_already_exists' ||
      normalizedCode == 'email_exists' ||
      normalizedMessage.contains('already registered') ||
      normalizedMessage.contains('already exists')) {
    return 'An account with this email already exists. Please log in or reset your password.';
  }

  if (normalizedCode == 'weak_password' ||
      normalizedMessage.contains('password should be') ||
      normalizedMessage.contains('weak password')) {
    return 'Please choose a stronger password (at least 6 characters).';
  }

  if (normalizedCode == 'email_address_invalid' ||
      normalizedCode == 'validation_failed' ||
      normalizedMessage.contains('invalid email')) {
    return 'Please check the email address you entered and try again.';
  }

  if (normalizedCode == 'over_request_rate_limit' ||
      normalizedCode == 'too_many_requests' ||
      status == 429 ||
      normalizedMessage.contains('rate limit') ||
      normalizedMessage.contains('too many')) {
    return 'Too many attempts. Please wait a moment and try again.';
  }

  if (normalizedCode.contains('mfa_verification_failed') ||
      normalizedCode.contains('mfa_invalid_code') ||
      normalizedCode.contains('invalid_code') ||
      normalizedMessage.contains('invalid code') ||
      normalizedMessage.contains('invalid totp') ||
      normalizedMessage.contains('verification failed')) {
    return 'Invalid verification code. Please try again.';
  }

  if (normalizedCode.contains('mfa_challenge_expired') ||
      normalizedMessage.contains('challenge expired') ||
      normalizedMessage.contains('expired code')) {
    return 'The verification code has expired. Please request a new one and try again.';
  }

  if (normalizedCode == 'signup_disabled') {
    return 'New sign-ups are temporarily unavailable. Please try again later.';
  }

  if (normalizedCode == 'user_banned') {
    return 'This account has been disabled. Please contact support for help.';
  }

  if ((status != null && status >= 500) ||
      normalizedMessage.contains('internal server error') ||
      normalizedMessage.contains('database error')) {
    return serverProblemMessage;
  }

  if (_looksLikeOffline(normalizedMessage)) return noInternetMessage;
  if (normalizedMessage.contains('timeout') ||
      normalizedMessage.contains('timed out')) {
    return timeoutMessage;
  }
  if (normalizedMessage.contains('socket') ||
      normalizedMessage.contains('network') ||
      normalizedMessage.contains('connection')) {
    return connectionProblemMessage;
  }

  return null;
}

String? _mapPostgrestException(sb.PostgrestException error) {
  final code = error.code ?? '';
  final message = error.message.toLowerCase();

  if (code == '23505') {
    final details = (error.details ?? '').toString().toLowerCase();
    if (message.contains('profiles_username_key') ||
        details.contains('username') ||
        message.contains('username')) {
      return 'This username is already taken. Please choose a different username.';
    }
    return 'This item already exists.';
  }
  if (code == '23502' || code == '23503') {
    return 'Some required information is missing or no longer available. Please refresh and try again.';
  }
  if (code == '42501' || code == 'PGRST301' || code == 'PGRST302') {
    return "You don't have permission to do that.";
  }
  if (code == 'PGRST116') {
    return "We couldn't find that item. It may have been removed.";
  }
  if (code == '57014' ||
      message.contains('timeout') ||
      message.contains('timed out')) {
    return timeoutMessage;
  }
  if (code == '429' ||
      message.contains('rate limit') ||
      message.contains('too many requests')) {
    return 'Too many requests. Please wait a moment and try again.';
  }
  if (_looksLikeOffline(message)) return noInternetMessage;
  if (message.contains('network') ||
      message.contains('socket') ||
      message.contains('connection')) {
    return connectionProblemMessage;
  }

  return serverProblemMessage;
}

String _mapStorageException(sb.StorageException error) {
  final status = int.tryParse(error.statusCode ?? '');
  final message = error.message.toLowerCase();

  if (status == 413 ||
      message.contains('too large') ||
      message.contains('maximum') ||
      message.contains('payload')) {
    return 'That image is too large. Please choose a smaller image.';
  }
  if (status == 415 ||
      message.contains('mime') ||
      message.contains('content type')) {
    return 'This image format is not supported. Please choose a JPG or PNG image.';
  }
  if (status == 401 ||
      status == 403 ||
      message.contains('row-level security') ||
      message.contains('permission') ||
      message.contains('not allowed')) {
    return "You don't have permission to upload this image.";
  }
  if (status == 404 || message.contains('not found')) {
    return 'The selected image could not be found. Please choose it again.';
  }
  if (_looksLikeOffline(message)) return noInternetMessage;
  if (message.contains('timeout') || message.contains('timed out')) {
    return timeoutMessage;
  }

  return 'Unable to upload your image. Please check your connection and try again.';
}

bool _looksLikeOffline(String text) {
  return text.contains('socketexception') ||
      text.contains('failed host lookup') ||
      text.contains('connection refused') ||
      text.contains('network is unreachable') ||
      text.contains('no address associated with hostname') ||
      text.contains('connection closed before full header') ||
      text.contains('connection reset') ||
      text.contains('xmlhttprequest error') ||
      text.contains('clientexception with socketexception');
}

/// Shows a friendly error message in a SnackBar.
void showAppError(
  BuildContext context,
  Object? error, {
  String fallback = 'Something went wrong. Please try again.',
}) {
  showAppMessage(context, friendlyErrorMessage(error, fallback: fallback));
}

/// Shows a user-facing message in a SnackBar, replacing any visible one.
void showAppMessage(BuildContext context, String message) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}
