import 'dart:math';

import '../constants/game_constants.dart';
import '../models/player.dart';
import '../models/role.dart';

/// Assigns unique royal roles randomly to players based on player count.
class RoleAssignmentService {
  RoleAssignmentService({Random? random}) : _random = random ?? Random();

  final Random _random;

  /// Returns the exact role lineup for [playerCount] (4 to 8).
  List<RoleType> rolesForPlayerCount(int playerCount) {
    final roles = GameConstants.rolesByPlayerCount[playerCount];
    if (roles == null) {
      throw ArgumentError.value(
        playerCount,
        'playerCount',
        'Player count must be between ${GameConstants.minPlayers} and ${GameConstants.maxPlayers}.',
      );
    }
    return List<RoleType>.unmodifiable(roles);
  }

  /// Returns a newly shuffled list of roles for [playerCount].
  List<RoleType> createShuffledRoles(int playerCount) {
    final roles = List<RoleType>.from(rolesForPlayerCount(playerCount));
    roles.shuffle(_random);
    return roles;
  }

  /// Randomly assigns exactly one unique role to every player in [players].
  Map<String, RoleType> assignRoles(List<Player> players) {
    final count = players.length;
    final roles = createShuffledRoles(count);

    final seenIds = <String>{};
    for (final player in players) {
      if (player.id.trim().isEmpty) {
        throw ArgumentError('Player id cannot be empty.');
      }
      if (!seenIds.add(player.id)) {
        throw ArgumentError('Duplicate player id "${player.id}" is not allowed.');
      }
    }

    final assignments = <String, RoleType>{};
    for (var i = 0; i < count; i++) {
      assignments[players[i].id] = roles[i];
    }
    return Map<String, RoleType>.unmodifiable(assignments);
  }
}
