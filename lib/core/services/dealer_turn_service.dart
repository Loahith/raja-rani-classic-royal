import '../constants/game_constants.dart';
import '../models/avatar_catalog.dart';
import '../models/bot_models.dart';
import '../models/player.dart';
import '../models/role.dart';

/// Result of validating player names, count, and seat order before match start.
class PlayerSetupValidation {
  const PlayerSetupValidation({
    required this.isValid,
    this.errorMessage,
    this.players = const [],
  });

  final bool isValid;
  final String? errorMessage;
  final List<Player> players;
}

/// Validates player setup and manages seat order and dealer rotation across rounds.
class DealerAndTurnService {
  const DealerAndTurnService();

  /// Applies default player names for empty entries and validates count & uniqueness.
  PlayerSetupValidation validateAndBuildPlayers(List<String> rawNames) {
    final count = rawNames.length;
    if (count < GameConstants.minPlayers || count > GameConstants.maxPlayers) {
      return PlayerSetupValidation(
        isValid: false,
        errorMessage:
            'Please configure between ${GameConstants.minPlayers} and ${GameConstants.maxPlayers} players.',
      );
    }

    final resolvedNames = <String>[];
    final seenLowercase = <String>{};

    for (var i = 0; i < count; i++) {
      final trimmed = rawNames[i].trim();
      final effectiveName =
          trimmed.isEmpty ? GameConstants.defaultPlayerName(i) : trimmed;

      if (effectiveName.isEmpty) {
        return const PlayerSetupValidation(
          isValid: false,
          errorMessage: 'Player names cannot be empty.',
        );
      }

      final normalized = effectiveName.toLowerCase();
      if (!seenLowercase.add(normalized)) {
        return PlayerSetupValidation(
          isValid: false,
          errorMessage:
              'Duplicate player name "$effectiveName". Each player must have a unique name.',
        );
      }
      resolvedNames.add(effectiveName);
    }

    final players = List<Player>.generate(
      count,
      (index) => Player(
        id: 'player_${index + 1}',
        name: resolvedNames[index],
        seatIndex: index,
      ),
      growable: false,
    );

    return PlayerSetupValidation(isValid: true, players: players);
  }

  /// Validates and builds a mixed human + AI bot roster bounded to 4–8 total players.
  PlayerSetupValidation buildMixedPlayers({
    required int totalPlayers,
    required int humanCount,
    required List<String> rawHumanNames,
    List<String>? humanAvatarIds,
    List<String>? rawBotNames,
    List<String>? botAvatarIds,
    BotDifficulty botDifficulty = BotDifficulty.medium,
    bool autoBotPersonalities = true,
    List<BotPersonality>? customBotPersonalities,
  }) {
    if (totalPlayers < GameConstants.minPlayers ||
        totalPlayers > GameConstants.maxPlayers) {
      return PlayerSetupValidation(
        isValid: false,
        errorMessage:
            'Total players must be between ${GameConstants.minPlayers} and ${GameConstants.maxPlayers}.',
      );
    }
    if (humanCount < 0 || humanCount > totalPlayers) {
      return const PlayerSetupValidation(
        isValid: false,
        errorMessage: 'Invalid human player count for selected table size.',
      );
    }

    final players = <Player>[];
    final seenLowercase = <String>{};
    final usedAvatarIds = <String>{};

    // 1. Validate and build human players first.
    for (var i = 0; i < humanCount; i++) {
      final raw = i < rawHumanNames.length ? rawHumanNames[i].trim() : '';
      final name = raw.isEmpty ? GameConstants.defaultPlayerName(i) : raw;
      if (!seenLowercase.add(name.toLowerCase())) {
        return PlayerSetupValidation(
          isValid: false,
          errorMessage:
              'Duplicate player name "$name". Each player must have a unique name.',
        );
      }

      final chosenAvatarId = (humanAvatarIds != null && i < humanAvatarIds.length)
          ? humanAvatarIds[i]
          : AvatarCatalog.defaultAvatarFor(i).id;
      final avatar = AvatarCatalog.find(avatarId: chosenAvatarId);
      usedAvatarIds.add(chosenAvatarId);

      players.add(
        Player(
          id: 'player_${i + 1}',
          name: name,
          seatIndex: i,
          avatarId: chosenAvatarId,
          avatarRole:
              avatar?.linkedRole ?? RoleType.values[i % RoleType.values.length],
          isBot: false,
        ),
      );
    }

    // 2. Automatically fill remaining slots up to [totalPlayers] with AI bots.
    final botCount = totalPlayers - humanCount;
    for (var b = 0; b < botCount; b++) {
      final seatIndex = humanCount + b;
      final rawBotName =
          (rawBotNames != null && b < rawBotNames.length)
              ? rawBotNames[b].trim()
              : '';

      late final String botName;
      if (rawBotName.isNotEmpty) {
        if (!seenLowercase.add(rawBotName.toLowerCase())) {
          return PlayerSetupValidation(
            isValid: false,
            errorMessage:
                'Duplicate player name "$rawBotName". Each player must have a unique name.',
          );
        }
        botName = rawBotName;
      } else {
        botName = BotRosterCatalog.nextUniqueName(b, seenLowercase);
      }

      final explicitAvatarId =
          (botAvatarIds != null && b < botAvatarIds.length)
              ? botAvatarIds[b]
              : null;
      final avatarItem = explicitAvatarId != null
          ? (AvatarCatalog.find(avatarId: explicitAvatarId) ??
              BotRosterCatalog.nextAvatar(b, usedAvatarIds))
          : BotRosterCatalog.nextAvatar(b, usedAvatarIds);
      usedAvatarIds.add(avatarItem.id);

      final personality = (!autoBotPersonalities &&
              customBotPersonalities != null &&
              b < customBotPersonalities.length)
          ? customBotPersonalities[b]
          : BotRosterCatalog.defaultPersonalityForSlot(b);

      players.add(
        Player(
          id: 'bot_${b + 1}',
          name: botName,
          seatIndex: seatIndex,
          avatarId: avatarItem.id,
          avatarRole: avatarItem.linkedRole ??
              RoleType.values[seatIndex % RoleType.values.length],
          isBot: true,
          botProfile: BotProfile(
            difficulty: botDifficulty,
            personality: personality,
          ),
        ),
      );
    }

    return PlayerSetupValidation(isValid: true, players: players);
  }

  /// Returns the effective preview names for display on the setup screen.
  List<String> resolveDisplayNames(List<String> rawNames) {
    return List<String>.generate(rawNames.length, (index) {
      final trimmed = rawNames[index].trim();
      return trimmed.isEmpty
          ? GameConstants.defaultPlayerName(index)
          : trimmed;
    }, growable: false);
  }

  /// Advances the dealer seat clockwise for the next round.
  int nextDealerIndex(int currentDealerIndex, int playerCount) {
    if (playerCount <= 0) return 0;
    return (currentDealerIndex + 1) % playerCount;
  }
}
