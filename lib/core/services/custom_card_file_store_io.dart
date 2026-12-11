import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'custom_card_file_store.dart';

CustomCardFileStore createPlatformCustomCardFileStore() =>
    _IoCustomCardFileStore();

class _IoCustomCardFileStore implements CustomCardFileStore {
  static const String _dirName = 'custom_role_cards';

  Future<Directory> _ensureCardsDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}$_dirName');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  String _safeFileName(String roleKey, String fingerprint) {
    final safeRole = roleKey.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '');
    final safeHash = fingerprint.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final name = '${safeRole}_$safeHash.png';
    if (!CustomCardFileStore.isSafeStorageKey(name)) {
      throw ArgumentError('Unsafe storage key.');
    }
    return name;
  }

  Future<File?> _resolveSafeFile(String storageKey) async {
    if (!CustomCardFileStore.isSafeStorageKey(storageKey)) return null;
    final dir = await _ensureCardsDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$storageKey');
    final parentPath = dir.absolute.path;
    if (!file.absolute.path.startsWith(parentPath)) return null;
    return file;
  }

  @override
  Future<String> writeBytes({
    required String roleKey,
    required String fingerprint,
    required Uint8List bytes,
  }) async {
    final key = _safeFileName(roleKey, fingerprint);
    final file = await _resolveSafeFile(key);
    if (file == null) {
      throw StateError('Unable to resolve application card directory.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return key;
  }

  @override
  Future<Uint8List?> readBytes(String storageKey) async {
    try {
      final file = await _resolveSafeFile(storageKey);
      if (file == null || !await file.exists()) return null;
      final data = await file.readAsBytes();
      return data.isEmpty ? null : data;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteByKey(String storageKey) async {
    try {
      final file = await _resolveSafeFile(storageKey);
      if (file != null && await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  @override
  Future<void> clearAll() async {
    try {
      final dir = await _ensureCardsDirectory();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {}
  }
}
