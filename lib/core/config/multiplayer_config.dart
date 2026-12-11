import 'package:flutter/foundation.dart';

/// Environment-aware configuration for the Stage 6 Node.js Socket.IO multiplayer server.
class MultiplayerConfig {
  const MultiplayerConfig._();

  /// Injected at build/run time via `--dart-define=MULTIPLAYER_SERVER_URL=...`.
  static const String definedServerUrl = String.fromEnvironment(
    'MULTIPLAYER_SERVER_URL',
    defaultValue: '',
  );

  /// Optional test/runtime override (used only in tests or debug tools).
  static String? runtimeOverrideUrl;

  /// Resolves the active multiplayer backend URL without hardcoding localhost in release builds.
  static String get serverUrl {
    final override = runtimeOverrideUrl?.trim();
    if (override != null && override.isNotEmpty) {
      return _stripTrailingSlash(override);
    }

    final configured = definedServerUrl.trim();
    if (configured.isNotEmpty) {
      return _stripTrailingSlash(configured);
    }

    // Only provide local developer defaults when running in debug mode.
    if (kDebugMode) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return 'http://10.0.2.2:4000';
      }
      return 'http://localhost:4000';
    }

    return '';
  }

  static bool get isConfigured => serverUrl.isNotEmpty;

  static String _stripTrailingSlash(String url) {
    var clean = url;
    while (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    return clean;
  }
}
