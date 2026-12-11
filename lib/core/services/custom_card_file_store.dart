import 'dart:typed_data';

import 'custom_card_file_store_stub.dart'
    if (dart.library.io) 'custom_card_file_store_io.dart'
    if (dart.library.js_interop) 'custom_card_file_store_web.dart' as platform_store;

/// Abstract application-managed storage for optimized custom card portrait bytes.
abstract class CustomCardFileStore {
  Future<String> writeBytes({
    required String roleKey,
    required String fingerprint,
    required Uint8List bytes,
  });

  Future<Uint8List?> readBytes(String storageKey);

  Future<void> deleteByKey(String storageKey);

  Future<void> clearAll();

  /// Validates that [storageKey] matches strict safe relative naming without traversal.
  static bool isSafeStorageKey(String key) {
    if (key.isEmpty || key.length > 96) return false;
    if (key.contains('..') || key.contains('/') || key.contains('\\')) {
      return false;
    }
    return RegExp(r'^[a-z0-9_]+\.png$').hasMatch(key);
  }
}

CustomCardFileStore createDefaultCustomCardFileStore() =>
    platform_store.createPlatformCustomCardFileStore();

/// Lightweight in-memory image store for unit and widget tests.
class InMemoryCustomCardFileStore implements CustomCardFileStore {
  final Map<String, Uint8List> _files = {};

  Map<String, Uint8List> get filesSnapshot => Map.unmodifiable(_files);

  @override
  Future<String> writeBytes({
    required String roleKey,
    required String fingerprint,
    required Uint8List bytes,
  }) async {
    final safeRole = roleKey.replaceAll(RegExp(r'[^a-z0-9_]'), '');
    final safeHash = fingerprint.replaceAll(RegExp(r'[^a-z0-9]'), '');
    final key = '${safeRole}_$safeHash.png';
    if (!CustomCardFileStore.isSafeStorageKey(key)) {
      throw ArgumentError('Unsafe storage key generated.');
    }
    _files[key] = Uint8List.fromList(bytes);
    return key;
  }

  @override
  Future<Uint8List?> readBytes(String storageKey) async {
    if (!CustomCardFileStore.isSafeStorageKey(storageKey)) return null;
    return _files[storageKey];
  }

  @override
  Future<void> deleteByKey(String storageKey) async {
    if (!CustomCardFileStore.isSafeStorageKey(storageKey)) return;
    _files.remove(storageKey);
  }

  @override
  Future<void> clearAll() async {
    _files.clear();
  }
}
