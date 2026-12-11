import 'package:material_ui/material_ui.dart';

import 'role.dart';

/// Represents a selectable cartoon, superhero, or royal character avatar.
class AvatarItem {
  const AvatarItem({
    required this.id,
    required this.name,
    required this.category,
    required this.assetPath,
    required this.accentColor,
    this.fallbackIcon = Icons.face_rounded,
    this.linkedRole,
  });

  final String id;
  final String name;
  final String category;
  final String assetPath;
  final Color accentColor;
  final IconData fallbackIcon;
  final RoleType? linkedRole;
}

/// Catalog containing all cartoon, superhero, anime, and royal avatars.
class AvatarCatalog {
  const AvatarCatalog._();

  static const List<String> categories = [
    'All',
    'Tom & Jerry',
    'Ben 10',
    'Power Rangers',
    'Avengers',
    'DC Heroes',
    'Pokémon',
    'Royal Classic',
  ];

  static const List<AvatarItem> all = [
    // Tom & Jerry
    AvatarItem(
      id: 'tom',
      name: 'Tom',
      category: 'Tom & Jerry',
      assetPath: 'assets/images/avatars/tom.png',
      accentColor: Color(0xFF5C6BC0),
      fallbackIcon: Icons.pets_rounded,
    ),
    AvatarItem(
      id: 'jerry',
      name: 'Jerry',
      category: 'Tom & Jerry',
      assetPath: 'assets/images/avatars/jerry.png',
      accentColor: Color(0xFFFFA726),
      fallbackIcon: Icons.cruelty_free_rounded,
    ),

    // Ben 10
    AvatarItem(
      id: 'ben10',
      name: 'Ben 10',
      category: 'Ben 10',
      assetPath: 'assets/images/avatars/ben10.png',
      accentColor: Color(0xFF76FF03),
      fallbackIcon: Icons.watch_rounded,
    ),
    AvatarItem(
      id: 'four_arms',
      name: 'Four Arms',
      category: 'Ben 10',
      assetPath: 'assets/images/avatars/four_arms.png',
      accentColor: Color(0xFFE53935),
      fallbackIcon: Icons.sports_mma_rounded,
    ),

    // Power Rangers
    AvatarItem(
      id: 'red_ranger',
      name: 'Red Ranger',
      category: 'Power Rangers',
      assetPath: 'assets/images/avatars/red_ranger.png',
      accentColor: Color(0xFFE53935),
      fallbackIcon: Icons.sports_kabaddi_rounded,
    ),
    AvatarItem(
      id: 'blue_ranger',
      name: 'Blue Ranger',
      category: 'Power Rangers',
      assetPath: 'assets/images/avatars/blue_ranger.png',
      accentColor: Color(0xFF1E88E5),
      fallbackIcon: Icons.sports_kabaddi_rounded,
    ),

    // Avengers / Marvel
    AvatarItem(
      id: 'iron_man',
      name: 'Iron Man',
      category: 'Avengers',
      assetPath: 'assets/images/avatars/iron_man.png',
      accentColor: Color(0xFFFFB300),
      fallbackIcon: Icons.shield_rounded,
    ),
    AvatarItem(
      id: 'spiderman',
      name: 'Spider-Man',
      category: 'Avengers',
      assetPath: 'assets/images/avatars/spiderman.png',
      accentColor: Color(0xFFE53935),
      fallbackIcon: Icons.bug_report_rounded,
    ),
    AvatarItem(
      id: 'captain_america',
      name: 'Captain America',
      category: 'Avengers',
      assetPath: 'assets/images/avatars/captain_america.png',
      accentColor: Color(0xFF1976D2),
      fallbackIcon: Icons.stars_rounded,
    ),
    AvatarItem(
      id: 'thor',
      name: 'Thor',
      category: 'Avengers',
      assetPath: 'assets/images/avatars/thor.png',
      accentColor: Color(0xFFFFCA28),
      fallbackIcon: Icons.bolt_rounded,
    ),
    AvatarItem(
      id: 'hulk',
      name: 'Hulk',
      category: 'Avengers',
      assetPath: 'assets/images/avatars/hulk.png',
      accentColor: Color(0xFF43A047),
      fallbackIcon: Icons.fitness_center_rounded,
    ),
    AvatarItem(
      id: 'black_panther',
      name: 'Black Panther',
      category: 'Avengers',
      assetPath: 'assets/images/avatars/black_panther.png',
      accentColor: Color(0xFF7E57C2),
      fallbackIcon: Icons.dark_mode_rounded,
    ),

    // DC Heroes
    AvatarItem(
      id: 'batman',
      name: 'Batman',
      category: 'DC Heroes',
      assetPath: 'assets/images/avatars/batman.png',
      accentColor: Color(0xFF78909C),
      fallbackIcon: Icons.nightlight_rounded,
    ),
    AvatarItem(
      id: 'superman',
      name: 'Superman',
      category: 'DC Heroes',
      assetPath: 'assets/images/avatars/superman.png',
      accentColor: Color(0xFF0288D1),
      fallbackIcon: Icons.diamond_rounded,
    ),
    AvatarItem(
      id: 'flash',
      name: 'Flash',
      category: 'DC Heroes',
      assetPath: 'assets/images/avatars/flash.png',
      accentColor: Color(0xFFFFD600),
      fallbackIcon: Icons.flash_on_rounded,
    ),

    // Pokémon
    AvatarItem(
      id: 'pikachu',
      name: 'Pikachu',
      category: 'Pokémon',
      assetPath: 'assets/images/avatars/pikachu.png',
      accentColor: Color(0xFFFFD600),
      fallbackIcon: Icons.electric_bolt_rounded,
    ),
    AvatarItem(
      id: 'charizard',
      name: 'Charizard',
      category: 'Pokémon',
      assetPath: 'assets/images/avatars/charizard.png',
      accentColor: Color(0xFFFF7043),
      fallbackIcon: Icons.local_fire_department_rounded,
    ),
    AvatarItem(
      id: 'gengar',
      name: 'Gengar',
      category: 'Pokémon',
      assetPath: 'assets/images/avatars/gengar.png',
      accentColor: Color(0xFF8E24AA),
      fallbackIcon: Icons.mood_bad_rounded,
    ),
    AvatarItem(
      id: 'mewtwo',
      name: 'Mewtwo',
      category: 'Pokémon',
      assetPath: 'assets/images/avatars/mewtwo.png',
      accentColor: Color(0xFFBA68C8),
      fallbackIcon: Icons.auto_awesome_rounded,
    ),
    AvatarItem(
      id: 'eevee',
      name: 'Eevee',
      category: 'Pokémon',
      assetPath: 'assets/images/avatars/eevee.png',
      accentColor: Color(0xFFA1887F),
      fallbackIcon: Icons.pets_rounded,
    ),
    AvatarItem(
      id: 'squirtle',
      name: 'Squirtle',
      category: 'Pokémon',
      assetPath: 'assets/images/avatars/squirtle.png',
      accentColor: Color(0xFF29B6F6),
      fallbackIcon: Icons.water_drop_rounded,
    ),

    // Royal Classic
    AvatarItem(
      id: 'raja',
      name: 'Raja',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/raja/raja_main.png',
      accentColor: Color(0xFFFFD54F),
      fallbackIcon: Icons.military_tech_rounded,
      linkedRole: RoleType.raja,
    ),
    AvatarItem(
      id: 'rani',
      name: 'Rani',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/rani/rani_main.png',
      accentColor: Color(0xFFEC407A),
      fallbackIcon: Icons.auto_awesome_rounded,
      linkedRole: RoleType.rani,
    ),
    AvatarItem(
      id: 'rajkumar',
      name: 'Rajkumar',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/rajkumar/rajkumar_main.png',
      accentColor: Color(0xFF42A5F5),
      fallbackIcon: Icons.person_rounded,
      linkedRole: RoleType.rajkumar,
    ),
    AvatarItem(
      id: 'mantri',
      name: 'Mantri',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/mantri/mantri_main.png',
      accentColor: Color(0xFF26A69A),
      fallbackIcon: Icons.menu_book_rounded,
      linkedRole: RoleType.mantri,
    ),
    AvatarItem(
      id: 'senapati',
      name: 'Senapati',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/senapati/senapati_main.png',
      accentColor: Color(0xFFFF7043),
      fallbackIcon: Icons.shield_rounded,
      linkedRole: RoleType.senapati,
    ),
    AvatarItem(
      id: 'soldier',
      name: 'Soldier',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/soldier/soldier_main.png',
      accentColor: Color(0xFF7E57C2),
      fallbackIcon: Icons.security_rounded,
      linkedRole: RoleType.soldier,
    ),
    AvatarItem(
      id: 'police',
      name: 'Police',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/police/police_main.png',
      accentColor: Color(0xFF29B6F6),
      fallbackIcon: Icons.local_police_rounded,
      linkedRole: RoleType.police,
    ),
    AvatarItem(
      id: 'thief',
      name: 'Thief',
      category: 'Royal Classic',
      assetPath: 'assets/images/characters/thief/thief_main.png',
      accentColor: Color(0xFFEF5350),
      fallbackIcon: Icons.masks_rounded,
      linkedRole: RoleType.thief,
    ),
  ];

  static AvatarItem? find({String? avatarId, RoleType? role}) {
    if (avatarId != null) {
      for (final a in all) {
        if (a.id == avatarId) return a;
      }
    }
    if (role != null) {
      for (final a in all) {
        if (a.linkedRole == role || a.id == role.name) return a;
      }
    }
    return null;
  }

  static AvatarItem defaultAvatarFor(int seatIndex) {
    // Default rotation of popular cartoon and superhero characters
    const defaultIds = [
      'tom',
      'jerry',
      'ben10',
      'red_ranger',
      'iron_man',
      'spiderman',
      'pikachu',
      'batman',
    ];
    final targetId = defaultIds[seatIndex % defaultIds.length];
    return find(avatarId: targetId) ?? all.first;
  }
}
