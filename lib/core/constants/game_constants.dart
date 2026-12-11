import '../models/role.dart';

/// Core game configuration constants for RAJA RANI : CLASSIC ROYAL.
class GameConstants {
  const GameConstants._();

  static const String gameTitle = 'RAJA RANI : CLASSIC ROYAL';
  static const int minPlayers = 4;
  static const int maxPlayers = 8;

  static const int minRounds = 1;
  static const int maxRounds = 10;
  static const int defaultRounds = 1;
  static const List<int> presetRoundCounts = [1, 3, 5, 10];

  static const List<int> supportedPlayerCounts = [4, 5, 6, 7, 8];
  static const List<String> supportedLanguages = ['English'];
  static const String defaultLanguage = 'English';

  /// Exact role lineup for each supported player count.
  static const Map<int, List<RoleType>> rolesByPlayerCount = {
    4: [
      RoleType.raja,
      RoleType.rani,
      RoleType.police,
      RoleType.thief,
    ],
    5: [
      RoleType.raja,
      RoleType.rani,
      RoleType.mantri,
      RoleType.police,
      RoleType.thief,
    ],
    6: [
      RoleType.raja,
      RoleType.rani,
      RoleType.mantri,
      RoleType.soldier,
      RoleType.police,
      RoleType.thief,
    ],
    7: [
      RoleType.raja,
      RoleType.rani,
      RoleType.rajkumar,
      RoleType.mantri,
      RoleType.soldier,
      RoleType.police,
      RoleType.thief,
    ],
    8: [
      RoleType.raja,
      RoleType.rani,
      RoleType.rajkumar,
      RoleType.mantri,
      RoleType.senapati,
      RoleType.soldier,
      RoleType.police,
      RoleType.thief,
    ],
  };

  /// Default base points for fixed-score roles.
  static const Map<RoleType, int> fixedRolePoints = {
    RoleType.raja: 1000,
    RoleType.rani: 500,
    RoleType.rajkumar: 400,
    RoleType.mantri: 300,
    RoleType.senapati: 250,
    RoleType.soldier: 200,
  };

  static const int policeCatchPoints = 100;
  static const int thiefEscapePoints = 100;

  static String defaultPlayerName(int seatIndex) => 'Player ${seatIndex + 1}';
}
