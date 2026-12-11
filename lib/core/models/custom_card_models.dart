import '../models/role.dart';

/// Card artwork display mode across offline, AI, and consented online games.
enum CardCustomizationMode {
  defaultCards,
  customCards,
  mixedCards,
}

extension CardCustomizationModeInfo on CardCustomizationMode {
  String get key => name;

  String get displayName {
    switch (this) {
      case CardCustomizationMode.defaultCards:
        return 'Default Cards';
      case CardCustomizationMode.customCards:
        return 'Custom Cards';
      case CardCustomizationMode.mixedCards:
        return 'Mixed Cards';
    }
  }

  String get description {
    switch (this) {
      case CardCustomizationMode.defaultCards:
        return 'Use the original royal character illustrations for all roles.';
      case CardCustomizationMode.customCards:
        return 'Use your personal photos for all customized roles, with original art fallback.';
      case CardCustomizationMode.mixedCards:
        return 'Choose specifically which roles use custom photos and keep original art for the rest.';
    }
  }

  static CardCustomizationMode fromKey(String? raw) {
    if (raw == CardCustomizationMode.defaultCards.name) {
      return CardCustomizationMode.defaultCards;
    }
    return CardCustomizationMode.mixedCards;
  }
}

/// Saved portrait customization metadata for one royal role.
class RoleCardCustomization {
  const RoleCardCustomization({
    required this.role,
    required this.storageKey,
    required this.imageHash,
    required this.byteLength,
    required this.mimeType,
    this.enabledInMixed = true,
    this.cropScale = 1.0,
    this.cropOffsetX = 0.0,
    this.cropOffsetY = 0.0,
    required this.updatedAtMs,
  });

  final RoleType role;
  final String storageKey;
  final String imageHash;
  final int byteLength;
  final String mimeType;
  final bool enabledInMixed;
  final double cropScale;
  final double cropOffsetX;
  final double cropOffsetY;
  final int updatedAtMs;

  RoleCardCustomization copyWith({
    String? storageKey,
    String? imageHash,
    int? byteLength,
    String? mimeType,
    bool? enabledInMixed,
    double? cropScale,
    double? cropOffsetX,
    double? cropOffsetY,
    int? updatedAtMs,
  }) {
    return RoleCardCustomization(
      role: role,
      storageKey: storageKey ?? this.storageKey,
      imageHash: imageHash ?? this.imageHash,
      byteLength: byteLength ?? this.byteLength,
      mimeType: mimeType ?? this.mimeType,
      enabledInMixed: enabledInMixed ?? this.enabledInMixed,
      cropScale: cropScale ?? this.cropScale,
      cropOffsetX: cropOffsetX ?? this.cropOffsetX,
      cropOffsetY: cropOffsetY ?? this.cropOffsetY,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'role': role.name,
        'storageKey': storageKey,
        'imageHash': imageHash,
        'byteLength': byteLength,
        'mimeType': mimeType,
        'enabledInMixed': enabledInMixed,
        'cropScale': cropScale,
        'cropOffsetX': cropOffsetX,
        'cropOffsetY': cropOffsetY,
        'updatedAtMs': updatedAtMs,
      };

  static RoleCardCustomization? fromJson(Map<String, dynamic> json) {
    final roleRaw = json['role']?.toString();
    RoleType? role;
    for (final candidate in RoleType.values) {
      if (candidate.name == roleRaw) {
        role = candidate;
        break;
      }
    }
    if (role == null) return null;

    final storageKey = json['storageKey']?.toString() ?? '';
    final imageHash = json['imageHash']?.toString() ?? '';
    if (storageKey.isEmpty || imageHash.isEmpty) return null;

    final mimeType = json['mimeType']?.toString() ?? 'image/png';
    if (mimeType != 'image/png' &&
        mimeType != 'image/jpeg' &&
        mimeType != 'image/webp') {
      return null;
    }

    return RoleCardCustomization(
      role: role,
      storageKey: storageKey,
      imageHash: imageHash,
      byteLength: (json['byteLength'] as num?)?.toInt() ?? 0,
      mimeType: mimeType,
      enabledInMixed: (json['enabledInMixed'] as bool?) ?? true,
      cropScale: ((json['cropScale'] as num?)?.toDouble() ?? 1.0).clamp(1.0, 4.0),
      cropOffsetX:
          ((json['cropOffsetX'] as num?)?.toDouble() ?? 0.0).clamp(-1.0, 1.0),
      cropOffsetY:
          ((json['cropOffsetY'] as num?)?.toDouble() ?? 0.0).clamp(-1.0, 1.0),
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Complete persisted deck personalization state across all 8 royal roles.
class CustomCardDeckState {
  const CustomCardDeckState({
    this.mode = CardCustomizationMode.mixedCards,
    this.customizations = const {},
  });

  final CardCustomizationMode mode;
  final Map<RoleType, RoleCardCustomization> customizations;

  bool get hasAnyCustomizations => customizations.isNotEmpty;

  int get savedCount => customizations.length;

  int get activeCount {
    if (mode == CardCustomizationMode.defaultCards) return 0;
    var count = 0;
    for (final role in customizations.keys) {
      if (resolveForRole(role) != null) count++;
    }
    return count;
  }

  /// Resolves the customization entry that should render for [role] under [mode].
  RoleCardCustomization? resolveForRole(RoleType role) {
    final entry = customizations[role];
    if (entry == null) return null;
    switch (mode) {
      case CardCustomizationMode.defaultCards:
        return null;
      case CardCustomizationMode.customCards:
        return entry;
      case CardCustomizationMode.mixedCards:
        return entry.enabledInMixed ? entry : null;
    }
  }

  CustomCardDeckState copyWith({
    CardCustomizationMode? mode,
    Map<RoleType, RoleCardCustomization>? customizations,
  }) {
    return CustomCardDeckState(
      mode: mode ?? this.mode,
      customizations: customizations ?? this.customizations,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.key,
        'customizations': {
          for (final entry in customizations.entries)
            entry.key.name: entry.value.toJson(),
        },
      };

  static CustomCardDeckState fromJson(Map<String, dynamic> json) {
    final mode = CardCustomizationModeInfo.fromKey(json['mode']?.toString());
    final rawMap = json['customizations'];
    final parsed = <RoleType, RoleCardCustomization>{};
    if (rawMap is Map) {
      for (final rawEntry in rawMap.entries) {
        final value = rawEntry.value;
        if (value is Map<String, dynamic>) {
          final item = RoleCardCustomization.fromJson(value);
          if (item != null) parsed[item.role] = item;
        } else if (value is Map) {
          final item = RoleCardCustomization.fromJson(
            Map<String, dynamic>.from(value),
          );
          if (item != null) parsed[item.role] = item;
        }
      }
    }
    return CustomCardDeckState(
      mode: mode,
      customizations: Map<RoleType, RoleCardCustomization>.unmodifiable(parsed),
    );
  }
}
