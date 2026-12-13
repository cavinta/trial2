import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../account_repository.dart';
import '../local_account_service.dart';

class SupabaseErrorMapper {
  SupabaseErrorMapper._();

  static bool isEmailNotConfirmed(AuthException error) {
    final code = (error.code ?? '').toLowerCase();
    final msg = error.message.toLowerCase();
    return code == 'email_not_confirmed' ||
        msg.contains('email not confirmed');
  }

  static bool isOtpExpired(AuthException error) {
    final code = (error.code ?? '').toLowerCase();
    final msg = error.message.toLowerCase();
    return code == 'otp_expired' || msg.contains('expired');
  }

  static String mapAuthExceptionMessage(
    AuthException error, {
    bool isSignIn = false,
    bool isOtpVerification = false,
  }) {
    final code = (error.code ?? '').toLowerCase();
    final msg = error.message.toLowerCase();

    if (code == 'invalid_credentials' ||
        (isSignIn && msg.contains('invalid login credentials'))) {
      return 'Invalid email or password. Please check your credentials and try again.';
    }
    if (isEmailNotConfirmed(error)) {
      return 'Your email address has not been verified yet. Please tap the confirmation link sent to your email.';
    }
    if (code == 'user_already_exists' ||
        msg.contains('already registered') ||
        msg.contains('already exists')) {
      return 'An account with this email address already exists.';
    }
    if (code == 'over_email_send_rate_limit' ||
        code == 'over_request_rate_limit' ||
        error.statusCode == '429') {
      return 'Too many requests right now. Please wait a moment and try again.';
    }
    if (isOtpVerification) {
      if (isOtpExpired(error)) {
        return 'This verification link or code has expired. Please request a new one.';
      }
      if (code == 'otp_disabled' ||
          msg.contains('token') ||
          msg.contains('invalid') ||
          msg.contains('otp')) {
        return 'Invalid or expired verification link or code. Please request a new one and try again.';
      }
    }
    if (code == 'weak_password') {
      return 'Password does not meet security requirements.';
    }
    if (code == 'same_password') {
      return 'New password must be different from your current password.';
    }
    if (error.message.trim().isNotEmpty) {
      return error.message.trim();
    }
    return 'Authentication failed. Please try again.';
  }

  static String? extractAuthCallbackErrorMessage(Uri uri) {
    final query = uri.queryParameters;
    final fragment = uri.fragment.isNotEmpty
        ? Uri.splitQueryString(uri.fragment)
        : const <String, String>{};

    final errorCode =
        (query['error_code'] ?? fragment['error_code'] ?? '').toLowerCase();
    final error = (query['error'] ?? fragment['error'] ?? '').toLowerCase();
    final description =
        (query['error_description'] ?? fragment['error_description'] ?? '')
            .replaceAll('+', ' ')
            .trim();

    if (errorCode.isEmpty && error.isEmpty && description.isEmpty) {
      return null;
    }

    if (errorCode == 'otp_expired' ||
        description.toLowerCase().contains('expired') ||
        description.toLowerCase().contains('invalid')) {
      return 'This email link is invalid or has expired. If you already confirmed your email, try signing in below. Otherwise, request a new link.';
    }

    if (description.isNotEmpty) {
      return description;
    }

    return 'Authentication link could not be verified. Please try signing in or request a new link.';
  }

  static bool isEmailVerificationCallback(Uri uri) {
    if (extractAuthCallbackErrorMessage(uri) != null) {
      return false;
    }

    final normalizedPath = uri.path.toLowerCase();
    if (normalizedPath == '/email-verified' ||
        normalizedPath == '/email-verified/') {
      return true;
    }

    final query = uri.queryParameters;
    final fragment = uri.fragment.isNotEmpty
        ? Uri.splitQueryString(uri.fragment)
        : const <String, String>{};

    final type = (query['type'] ?? fragment['type'] ?? '').toLowerCase();
    if (type == 'recovery') {
      return false;
    }
    if (type == 'signup' || type == 'email' || type == 'email_change') {
      return true;
    }

    final verifiedFlag =
        (query['verified'] ?? fragment['verified'] ?? '').toLowerCase();
    if (verifiedFlag == 'true' || verifiedFlag == '1') {
      return true;
    }

    final hasCode = (query['code'] ?? '').trim().isNotEmpty;
    final hasTokenHash = (query['token_hash'] ?? '').trim().isNotEmpty;
    final hasAccessToken =
        (fragment['access_token'] ?? query['access_token'] ?? '')
            .trim()
            .isNotEmpty;

    return hasCode || hasTokenHash || hasAccessToken;
  }

  static Exception mapPostgrestException(PostgrestException error) {
    final code = error.code ?? '';
    final details = '${error.message} ${error.details ?? ''}'.toLowerCase();

    if (code == '42501' || details.contains('permission denied')) {
      return const AccountRepositoryException(
        'Database permissions for your profile are not configured yet (42501). '
        'Please run supabase/migrations/002_grant_table_privileges.sql in Supabase SQL Editor and try again.',
      );
    }

    if (code == '23505') {
      if (details.contains('username')) {
        return const DuplicateAccountException(
          'That username is already registered. Please choose another.',
        );
      }
      if (details.contains('mobile')) {
        return const DuplicateAccountException(
          'An account with this mobile number already exists.',
        );
      }
      if (details.contains('email')) {
        return const DuplicateAccountException(
          'An account with this email address already exists.',
        );
      }
      return const DuplicateAccountException(
        'An account with these details already exists.',
      );
    }

    return AccountRepositoryException(
      error.message.trim().isNotEmpty
          ? error.message.trim()
          : 'Could not save your data to the server. Please try again.',
    );
  }

  static AccountRepositoryException mapStorageException(StorageException error) {
    final msg = error.message.trim();
    if (msg.isNotEmpty) {
      return AccountRepositoryException('Document upload failed: $msg');
    }
    return const AccountRepositoryException(
      'Unable to upload document right now. Please try again.',
    );
  }

  static String mapGenericError(Object error) {
    if (error is SocketException) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (error is AuthException) {
      return mapAuthExceptionMessage(error);
    }
    if (error is PostgrestException) {
      return mapPostgrestException(error).toString();
    }
    if (error is StorageException) {
      return mapStorageException(error).message;
    }
    if (error is AccountRepositoryException) {
      return error.message;
    }
    if (error is DuplicateAccountException) {
      return error.message;
    }
    return 'Something went wrong while communicating with RideWise servers. Please try again.';
  }
}
