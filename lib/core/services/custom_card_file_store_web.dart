import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'custom_card_file_store.dart';

CustomCardFileStore createPlatformCustomCardFileStore() =>
    _WebCustomCardFileStore();

class _WebCustomCardFileStore implements CustomCardFileStore {
  static const String _prefix = 'rr_custom_card_blob_';

  String _prefKey(String storageKey) => '$_prefix$storageKey';

  @override
  Future<String> writeBytes({
    required String roleKey,
    required String fingerprint,
    required Uint8List bytes,
  }) async {
    final safeRole = roleKey.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    final safeHash = fingerprint.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final key = '${safeRole}_$safeHash.png';
    if (!CustomCardFileStore.isSafeStorageKey(key)) {
      throw ArgumentError('Unsafe storage key.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey(key), base64Encode(bytes));
    return key;
  }

  @override
  Future<Uint8List?> readBytes(String storageKey) async {
    if (!CustomCardFileStore.isSafeStorageKey(storageKey)) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = prefs.getString(_prefKey(storageKey));
      if (encoded == null || encoded.isEmpty) return null;
      return base64Decode(encoded);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteByKey(String storageKey) async {
    if (!CustomCardFileStore.isSafeStorageKey(storageKey)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefKey(storageKey));
  }

  @override
  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    final keysToRemove = prefs
        .getKeys()
        .where((k) => k.startsWith(_prefix))
        .toList(growable: false);
    for (final k in keysToRemove) {
      await prefs.remove(k);
    }
  }
}
