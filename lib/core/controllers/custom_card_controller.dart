import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/custom_card_models.dart';
import '../models/role.dart';
import '../services/custom_card_file_store.dart';
import '../services/custom_card_image_processor.dart';
import '../services/custom_card_storage.dart';

/// Manages local custom photo cards, memory-safe image caching, fallback logic,
/// and consent-gated online payload serialization.
class CustomCardController extends ChangeNotifier {
  CustomCardController({
    CustomCardStorage? storage,
    CustomCardFileStore? fileStore,
  })  : _storage = storage ?? const SharedPreferencesCustomCardStorage(),
        _fileStore = fileStore ?? createDefaultCustomCardFileStore();

  final CustomCardStorage _storage;
  final CustomCardFileStore _fileStore;

  CustomCardDeckState _state = const CustomCardDeckState();
  bool _initialized = false;
  final Map<RoleType, MemoryImage> _imageCache = {};
  final Map<RoleType, String> _cachedHashes = {};

  CustomCardDeckState get state => _state;
  CardCustomizationMode get mode => _state.mode;
  bool get isInitialized => _initialized;
  bool get hasAnyCustomizations => _state.hasAnyCustomizations;

  /// Returns the cached custom portrait [ImageProvider] that should render for
  /// [role] under the active [CardCustomizationMode], or `null` to use default artwork.
  ImageProvider? activePortraitForRole(RoleType role) {
    final resolved = _state.resolveForRole(role);
    if (resolved == null) return null;
    return _imageCache[role];
  }

  /// Returns the saved custom portrait [ImageProvider] for [role] regardless
  /// of current mode (for previewing in Custom Cards management), or `null`.
  ImageProvider? savedPortraitForRole(RoleType role) {
    return _imageCache[role];
  }

  /// Returns raw cached bytes for [role] if present in memory/store.
  Uint8List? activeBytesForRole(RoleType role) {
    final resolved = _state.resolveForRole(role);
    if (resolved == null) return null;
    return _imageCache[role]?.bytes;
  }

  /// Loads saved metadata and pre-warms valid custom images into memory cache.
  ///
  /// Missing, unreadable, or corrupted stored files are pruned cleanly so the
  /// card falls back to the original royal artwork without errors.
  Future<void> initialize() async {
    final loaded = await _storage.load();
    final validMap = <RoleType, RoleCardCustomization>{};
    var metadataDirty = false;

    for (final entry in loaded.customizations.entries) {
      final record = entry.value;
      final bytes = await _fileStore.readBytes(record.storageKey);
      if (bytes == null ||
          CustomCardImageProcessor.detectSupportedMimeType(bytes) == null) {
        metadataDirty = true;
        await _fileStore.deleteByKey(record.storageKey);
        continue;
      }
      validMap[entry.key] = record;
      _cacheImage(entry.key, record.imageHash, bytes);
    }

    _state = loaded.copyWith(
      customizations: Map<RoleType, RoleCardCustomization>.unmodifiable(validMap),
    );
    _initialized = true;
    if (metadataDirty) {
      await _storage.save(_state);
    }
    notifyListeners();
  }

  void _cacheImage(RoleType role, String hash, Uint8List bytes) {
    if (_cachedHashes[role] == hash && _imageCache.containsKey(role)) {
      return;
    }
    final previous = _imageCache.remove(role);
    previous?.evict();
    _imageCache[role] = MemoryImage(bytes);
    _cachedHashes[role] = hash;
  }

  void _evictRoleCache(RoleType role) {
    final previous = _imageCache.remove(role);
    previous?.evict();
    _cachedHashes.remove(role);
  }

  /// Changes active card customization mode (Default / Custom / Mixed).
  Future<void> setMode(CardCustomizationMode nextMode) async {
    if (_state.mode == nextMode) return;
    _state = _state.copyWith(mode: nextMode);
    notifyListeners();
    await _storage.save(_state);
  }

  /// Enables or disables a specific role card when in Mixed Cards mode.
  Future<void> setRoleEnabledInMixed(RoleType role, bool enabled) async {
    final existing = _state.customizations[role];
    if (existing == null || existing.enabledInMixed == enabled) return;

    final nextMap = Map<RoleType, RoleCardCustomization>.from(_state.customizations);
    nextMap[role] = existing.copyWith(enabledInMixed: enabled);
    _state = _state.copyWith(
      customizations: Map<RoleType, RoleCardCustomization>.unmodifiable(nextMap),
    );
    notifyListeners();
    await _storage.save(_state);
  }

  /// Saves an optimized, cropped portrait for [role], replacing any prior photo
  /// cleanly without keeping duplicate or orphaned image files.
  Future<RoleCardCustomization> saveCustomPortrait({
    required RoleType role,
    required ProcessedPortraitResult processed,
    double cropScale = 1.0,
    double cropOffsetX = 0.0,
    double cropOffsetY = 0.0,
  }) async {
    final existing = _state.customizations[role];
    String storageKey;
    if (existing != null && existing.imageHash == processed.fingerprint) {
      // Reuse existing file when cropped image content is identical.
      final existingBytes = await _fileStore.readBytes(existing.storageKey);
      if (existingBytes != null) {
        storageKey = existing.storageKey;
      } else {
        storageKey = await _fileStore.writeBytes(
          roleKey: role.name,
          fingerprint: processed.fingerprint,
          bytes: processed.bytes,
        );
      }
    } else {
      storageKey = await _fileStore.writeBytes(
        roleKey: role.name,
        fingerprint: processed.fingerprint,
        bytes: processed.bytes,
      );
      if (existing != null && existing.storageKey != storageKey) {
        await _fileStore.deleteByKey(existing.storageKey);
      }
    }

    final record = RoleCardCustomization(
      role: role,
      storageKey: storageKey,
      imageHash: processed.fingerprint,
      byteLength: processed.bytes.length,
      mimeType: processed.mimeType,
      enabledInMixed: true,
      cropScale: cropScale.clamp(1.0, 4.0),
      cropOffsetX: cropOffsetX.clamp(-1.0, 1.0),
      cropOffsetY: cropOffsetY.clamp(-1.0, 1.0),
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );

    final nextMap = Map<RoleType, RoleCardCustomization>.from(_state.customizations);
    nextMap[role] = record;

    // If user customized a card while previously in Default mode, switch cleanly
    // to Mixed Cards so their new photo is immediately usable with per-role toggles.
    final nextMode = _state.mode == CardCustomizationMode.defaultCards
        ? CardCustomizationMode.mixedCards
        : _state.mode;

    _state = _state.copyWith(
      mode: nextMode,
      customizations: Map<RoleType, RoleCardCustomization>.unmodifiable(nextMap),
    );
    _cacheImage(role, record.imageHash, processed.bytes);
    notifyListeners();
    await _storage.save(_state);
    return record;
  }

  /// Removes a single role's custom portrait and restores the original artwork.
  Future<void> removeCustomPortrait(RoleType role) async {
    final existing = _state.customizations[role];
    if (existing == null) return;

    final nextMap = Map<RoleType, RoleCardCustomization>.from(_state.customizations);
    nextMap.remove(role);
    _state = _state.copyWith(
      customizations: Map<RoleType, RoleCardCustomization>.unmodifiable(nextMap),
    );
    _evictRoleCache(role);
    notifyListeners();

    await _fileStore.deleteByKey(existing.storageKey);
    await _storage.save(_state);
  }

  /// Resets all custom role card photos & metadata without touching settings or profile.
  Future<void> resetAllCustomizations() async {
    for (final role in _imageCache.keys.toList(growable: false)) {
      _evictRoleCache(role);
    }
    _state = const CustomCardDeckState(
      mode: CardCustomizationMode.defaultCards,
      customizations: {},
    );
    notifyListeners();

    await _fileStore.clearAll();
    await _storage.clear();
  }

  /// Exports active custom cards strictly for user-consented online room sharing.
  /// Strips all local file paths/storage keys, caps total encoded payload safely
  /// below Socket.IO's default 1 MB frame limit, and yields between cards.
  Future<List<Map<String, dynamic>>> exportValidatedSharePayload() async {
    if (_state.mode == CardCustomizationMode.defaultCards) {
      return const [];
    }
    final activeRoles = <RoleType>[];
    for (final role in RoleType.values) {
      if (_state.resolveForRole(role) != null) {
        activeRoles.add(role);
      }
    }
    if (activeRoles.isEmpty) return const [];

    // Keep combined raw bytes <= 600 KB (~800 KB base64) so even 8 cards never
    // trip Engine.IO's default 1 MB disconnect limit or stall mobile connections.
    const maxTotalRawBytes = 600 * 1024;
    final perCardMaxBytes = math.min(
      CustomCardImageProcessor.maxOnlineSharedBytes,
      math.max(55 * 1024, maxTotalRawBytes ~/ activeRoles.length),
    );

    final payload = <Map<String, dynamic>>[];
    for (final role in activeRoles) {
      final resolved = _state.resolveForRole(role);
      if (resolved == null) continue;
      final cached = _imageCache[role]?.bytes ??
          await _fileStore.readBytes(resolved.storageKey);
      if (cached == null || cached.isEmpty) continue;

      Uint8List shareBytes = cached;
      if (shareBytes.length > perCardMaxBytes) {
        // Yield so Flutter UI & Socket.IO keep-alive pings stay responsive.
        await Future<void>.delayed(Duration.zero);
        try {
          final compressed = await CustomCardImageProcessor.cropAndOptimize(
            sourceBytes: shareBytes,
            maxBytes: perCardMaxBytes,
          );
          shareBytes = compressed.bytes;
        } catch (err) {
          debugPrint(
            '[CustomCardController] Skipping ${role.name} from room share: $err',
          );
          continue;
        }
      }
      payload.add({
        'role': role.name,
        'mimeType': resolved.mimeType,
        'dataBase64': base64Encode(shareBytes),
      });
    }
    return payload;
  }

  @override
  void dispose() {
    for (final image in _imageCache.values) {
      image.evict();
    }
    _imageCache.clear();
    _cachedHashes.clear();
    super.dispose();
  }
}
