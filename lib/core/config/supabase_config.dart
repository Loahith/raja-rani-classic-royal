import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Centralized configuration and safe initializer for Supabase client.
class SupabaseConfig {
  const SupabaseConfig._();

  /// Supabase project URL injected via `--dart-define=SUPABASE_URL=...`
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  /// Supabase anon public key injected via `--dart-define=SUPABASE_ANON_KEY=...`
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Returns `true` only if both project URL and anon public key are populated.
  static bool get isConfigured =>
      normalizedUrl.isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  /// Normalizes the Supabase URL (strips trailing `/rest/v1/` or `/` if pasted
  /// from the REST endpoint field).
  static String get normalizedUrl {
    var url = supabaseUrl.trim();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.endsWith('/rest/v1')) {
      url = url.substring(0, url.length - '/rest/v1'.length);
    }
    return url;
  }

  static bool _initialized = false;
  static Future<bool>? _initFuture;
  static bool get isInitialized => _initialized;

  /// Safely initializes Supabase if configured.
  /// Concurrent calls coalesce onto a single in-flight future so slow or
  /// offline networks never hang application startup.
  static Future<bool> initialize() {
    if (_initialized) return Future<bool>.value(true);
    try {
      // Reuse existing singleton if Supabase was already initialized.
      Supabase.instance.client;
      _initialized = true;
      return Future<bool>.value(true);
    } catch (_) {}
    return _initFuture ??= _performInitialize();
  }

  static Future<bool> _performInitialize() async {
    if (!isConfigured) {
      debugPrint(
        '[SupabaseConfig] Notice: Supabase URL or Anon Key not configured. '
        'Operating in Offline / Guest Mode.',
      );
      return false;
    }

    try {
      await Supabase.initialize(
        url: normalizedUrl,
        publishableKey: supabaseAnonKey.trim(),
      ).timeout(const Duration(seconds: 15));
      _initialized = true;
      debugPrint('[SupabaseConfig] Supabase successfully initialized.');
      return true;
    } catch (e, stack) {
      try {
        Supabase.instance.client;
        _initialized = true;
        return true;
      } catch (_) {}
      _initFuture = null;
      debugPrint('[SupabaseConfig] Error initializing Supabase: $e\n$stack');
      return false;
    }
  }

  /// Returns the Supabase client instance if initialized, or null.
  static SupabaseClient? get client {
    if (!_initialized) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }
}
