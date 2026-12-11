/// All royal court roles supported in Raja Rani: Classic Royal.
enum RoleType {
  raja,
  rani,
  rajkumar,
  mantri,
  senapati,
  soldier,
  police,
  thief,
}

/// Metadata describing a role, independent of any UI toolkit.
class RoleDefinition {
  const RoleDefinition({
    required this.type,
    required this.rankOrder,
    required this.displayName,
    required this.royalTitle,
    required this.pointsLabel,
    required this.description,
    required this.isPublicAfterChits,
    required this.accentHex,
  });

  final RoleType type;

  /// Ascending rank index (1 = highest rank Raja, 8 = lowest rank Thief).
  final int rankOrder;
  final String displayName;
  final String royalTitle;
  final String pointsLabel;
  final String description;
  final bool isPublicAfterChits;
  final int accentHex;
}

/// Central registry of all Stage 1 role definitions.
class RoleCatalog {
  const RoleCatalog._();

  static const Map<RoleType, RoleDefinition> definitions = {
    RoleType.raja: RoleDefinition(
      type: RoleType.raja,
      rankOrder: 1,
      displayName: 'Raja',
      royalTitle: 'The Sovereign King',
      pointsLabel: '1000 pts',
      description:
          'Highest rank! Starts the round publicly and must find the Rani. Worth 1000 points.',
      isPublicAfterChits: true,
      accentHex: 0xFFFFD54F,
    ),
    RoleType.rani: RoleDefinition(
      type: RoleType.rani,
      rankOrder: 2,
      displayName: 'Rani',
      royalTitle: 'The Royal Queen',
      pointsLabel: '500 pts',
      description:
          'Found by the Raja, then searches for the next royal rank down. Worth 500 points.',
      isPublicAfterChits: false,
      accentHex: 0xFFF06292,
    ),
    RoleType.rajkumar: RoleDefinition(
      type: RoleType.rajkumar,
      rankOrder: 3,
      displayName: 'Rajkumar',
      royalTitle: 'The Crown Prince',
      pointsLabel: '400 pts',
      description:
          'Found by the Rani, then searches for the Mantri. Worth 400 points.',
      isPublicAfterChits: false,
      accentHex: 0xFF64B5F6,
    ),
    RoleType.mantri: RoleDefinition(
      type: RoleType.mantri,
      rankOrder: 4,
      displayName: 'Mantri',
      royalTitle: 'The Royal Minister',
      pointsLabel: '300 pts',
      description:
          'Searches for the next lower rank in the court. Worth 300 points.',
      isPublicAfterChits: false,
      accentHex: 0xFF81C784,
    ),
    RoleType.senapati: RoleDefinition(
      type: RoleType.senapati,
      rankOrder: 5,
      displayName: 'Senapati',
      royalTitle: 'The Commander',
      pointsLabel: '250 pts',
      description:
          'Leads the royal army and searches for the Soldier. Worth 250 points.',
      isPublicAfterChits: false,
      accentHex: 0xFFFFB74D,
    ),
    RoleType.soldier: RoleDefinition(
      type: RoleType.soldier,
      rankOrder: 6,
      displayName: 'Soldier',
      royalTitle: 'The Palace Guard',
      pointsLabel: '200 pts',
      description:
          'Protects the gates and searches for the Police. Worth 200 points.',
      isPublicAfterChits: false,
      accentHex: 0xFF4DB6AC,
    ),
    RoleType.police: RoleDefinition(
      type: RoleType.police,
      rankOrder: 7,
      displayName: 'Police',
      royalTitle: 'The Royal Investigator',
      pointsLabel: '100 pts',
      description:
          'Final hunter in the chain! Catch the Thief to earn 100 points.',
      isPublicAfterChits: false,
      accentHex: 0xFF4FC3F7,
    ),
    RoleType.thief: RoleDefinition(
      type: RoleType.thief,
      rankOrder: 8,
      displayName: 'Thief',
      royalTitle: 'The Shadow Rogue',
      pointsLabel: '0 pts',
      description:
          'Lowest rank! Worth 0 points if caught—try to swap up into a higher card.',
      isPublicAfterChits: false,
      accentHex: 0xFFE57373,
    ),
  };

  static RoleDefinition of(RoleType type) => definitions[type]!;
}
