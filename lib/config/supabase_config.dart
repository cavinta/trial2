import 'package:flutter/foundation.dart';

class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment('SUPABASE_URL');

  static const String _publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static const String _legacyAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Deep-link callback URI registered in AndroidManifest.xml, Info.plist,
  /// and Supabase Dashboard -> Authentication -> URL Configuration -> Redirect URLs.
  static const String mobileRedirectUrl = 'io.ridewise://login-callback';

  static String? get redirectUrl {
    if (!kIsWeb) return mobileRedirectUrl;
    final uri = Uri.base;
    if (uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return uri.origin;
    }
    return null;
  }

  /// Uses the modern `sb_publishable_...` key when provided, falling back to
  /// `SUPABASE_ANON_KEY` for backward compatibility.
  static String get publishableKey =>
      _publishableKey.isNotEmpty ? _publishableKey : _legacyAnonKey;

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;
}
