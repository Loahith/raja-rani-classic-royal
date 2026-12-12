import 'package:flutter/foundation.dart';

/// Environment-aware configuration for the Node.js + Express + Socket.IO multiplayer backend.
class MultiplayerConfig {
  const MultiplayerConfig._();

  /// Production Render HTTPS/WSS multiplayer backend URL.
  static const String defaultProductionServerUrl =
      'https://raja-rani-classic-royal.onrender.com';

  /// Optional compile-time override via `--dart-define=MULTIPLAYER_SERVER_URL=...`.
  static const String definedServerUrl = String.fromEnvironment(
    'MULTIPLAYER_SERVER_URL',
    defaultValue: '',
  );

  /// Opt-in flag to point debug builds at the deployed Render backend during testing.
  static const bool useProductionServerInDebug = bool.fromEnvironment(
    'USE_PRODUCTION_SERVER',
    defaultValue: false,
  );

  /// Optional test/runtime override (used only in tests or debug tools).
  static String? runtimeOverrideUrl;

  /// Resolves the active multiplayer backend URL:
  /// - Release/Profile builds ALWAYS use HTTPS production (never localhost).
  /// - Debug builds keep local dev defaults unless overridden or `USE_PRODUCTION_SERVER=true`.
  static String get serverUrl => resolveServerUrl(
        isReleaseMode: !kDebugMode,
        overrideUrl: runtimeOverrideUrl,
        compiledUrl: definedServerUrl,
        platform: defaultTargetPlatform,
        isWeb: kIsWeb,
        useProductionInDebug: useProductionServerInDebug,
      );

  /// Deterministic resolver used across runtime and unit tests.
  static String resolveServerUrl({
    required bool isReleaseMode,
    String? overrideUrl,
    String? compiledUrl,
    TargetPlatform? platform,
    bool isWeb = false,
    bool useProductionInDebug = false,
  }) {
    final override = _normalizeUrl(overrideUrl);
    if (override.isNotEmpty) {
      if (!isReleaseMode || !isLocalDevHost(override)) {
        return override;
      }
      return defaultProductionServerUrl;
    }

    final configured = _normalizeUrl(compiledUrl);
    if (configured.isNotEmpty) {
      if (isReleaseMode && isLocalDevHost(configured)) {
        debugPrint(
          '[MultiplayerConfig] Ignoring local development URL "$configured" in release mode; using production backend.',
        );
        return defaultProductionServerUrl;
      }
      return configured;
    }

    if (isReleaseMode || useProductionInDebug) {
      return defaultProductionServerUrl;
    }

    if (!isWeb && platform == TargetPlatform.android) {
      return 'http://10.0.2.2:4000';
    }
    return 'http://localhost:4000';
  }

  /// Returns `true` when [rawUrl] targets loopback/emulator local dev hosts.
  static bool isLocalDevHost(String rawUrl) {
    final uri = Uri.tryParse(rawUrl.trim());
    final host = uri?.host.toLowerCase() ?? '';
    return host == 'localhost' ||
        host == '127.0.0.1' ||
        host == '::1' ||
        host == '0.0.0.0' ||
        host == '10.0.2.2';
  }

  static bool get isConfigured => serverUrl.isNotEmpty;

  static String _normalizeUrl(String? url) {
    var clean = url?.trim() ?? '';
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    return clean;
  }
}
