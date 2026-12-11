import '../constants/game_constants.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../models/role.dart';
import '../models/round_models.dart';

/// Result of resolving a single rank-chain guess (match or card swap).
class RankGuessResolution {
  const RankGuessResolution({
    required this.outcome,
    required this.updatedAssignments,
    required this.updatedConfirmedPlayerIds,
    required this.nextSearcherPlayerId,
    required this.nextSearcherRole,
    required this.nextTargetRole,
  });

  final GuessOutcome outcome;
  final Map<String, RoleType> updatedAssignments;
  final Set<String> updatedConfirmedPlayerIds;
  final String? nextSearcherPlayerId;
  final RoleType? nextSearcherRole;
  final RoleType? nextTargetRole;
}

/// Manages the descending rank chain (Raja -> Rani -> ... -> Police -> Thief)
/// and card swaps on incorrect guesses.
class RankChainService {
  const RankChainService();

  /// Returns the descending rank chain for [playerCount].
  List<RoleType> rankChainForPlayerCount(int playerCount) {
    final roles = GameConstants.rolesByPlayerCount[playerCount];
    if (roles == null) {
      throw ArgumentError.value(
        playerCount,
        'playerCount',
        'Player count must be between ${GameConstants.minPlayers} and ${GameConstants.maxPlayers}.',
      );
    }
    final sorted = List<RoleType>.from(roles)
      ..sort(
        (a, b) =>
            RoleCatalog.of(a).rankOrder.compareTo(RoleCatalog.of(b).rankOrder),
      );
    return List<RoleType>.unmodifiable(sorted);
  }

  /// Returns the next lower role after [role] in the active player count's chain.
  RoleType? nextRoleAfter(int playerCount, RoleType role) {
    final chain = rankChainForPlayerCount(playerCount);
    final idx = chain.indexOf(role);
    if (idx < 0 || idx + 1 >= chain.length) {
      return null;
    }
    return chain[idx + 1];
  }

  /// Returns all unconfirmed players other than the current searcher.
  List<Player> eligibleTargets(GameState state) {
    return state.players
        .where(
          (player) =>
              player.id != state.currentSearcherPlayerId &&
              !state.confirmedPlayerIds.contains(player.id),
        )
        .toList(growable: false);
  }

  /// Resolves a guess by [state.currentSearcherPlayerId] for [state.targetRole].
  ///
  /// - If [guessedPlayerId] holds [state.targetRole]: locks the searcher, and
  ///   advances the turn to the found player to search for the next lower role.
  /// - If wrong: swaps the cards between searcher and [guessedPlayerId]; the
  ///   player who just received [state.currentSearcherRole] searches again for
  ///   [state.targetRole].
  RankGuessResolution resolveGuess({
    required GameState state,
    required String guessedPlayerId,
  }) {
    if (state.phase != GamePhase.rankHunt) {
      throw StateError('Guesses are only allowed during rankHunt phase.');
    }

    final searcherId = state.currentSearcherPlayerId;
    final searcherRole = state.currentSearcherRole;
    final targetRole = state.targetRole;

    if (searcherId == null || searcherRole == null || targetRole == null) {
      throw StateError('Active rank hunt state is incomplete.');
    }
    if (guessedPlayerId == searcherId) {
      throw ArgumentError('A player cannot choose themselves.');
    }
    if (state.confirmedPlayerIds.contains(guessedPlayerId)) {
      throw ArgumentError(
        'Cannot target a player whose rank is already confirmed.',
      );
    }

    final actualGuessedRole = state.assignments[guessedPlayerId];
    if (actualGuessedRole == null) {
      throw ArgumentError.value(
        guessedPlayerId,
        'guessedPlayerId',
        'Chosen player is not part of the active round.',
      );
    }

    final isCorrect = actualGuessedRole == targetRole;
    final updatedAssignments = Map<String, RoleType>.from(state.assignments);
    final updatedConfirmed = Set<String>.from(state.confirmedPlayerIds);

    if (isCorrect) {
      updatedConfirmed.add(searcherId);
      final followingTarget = nextRoleAfter(state.players.length, targetRole);
      if (followingTarget == null) {
        // Final rank (Thief) was just found by Police; lock everyone remaining.
        updatedConfirmed.add(guessedPlayerId);
        final outcome = GuessOutcome(
          searcherPlayerId: searcherId,
          searcherRole: searcherRole,
          targetRole: targetRole,
          guessedPlayerId: guessedPlayerId,
          actualGuessedRole: actualGuessedRole,
          isCorrect: true,
        );
        return RankGuessResolution(
          outcome: outcome,
          updatedAssignments: Map<String, RoleType>.unmodifiable(updatedAssignments),
          updatedConfirmedPlayerIds: Set<String>.unmodifiable(updatedConfirmed),
          nextSearcherPlayerId: null,
          nextSearcherRole: null,
          nextTargetRole: null,
        );
      }

      final outcome = GuessOutcome(
        searcherPlayerId: searcherId,
        searcherRole: searcherRole,
        targetRole: targetRole,
        guessedPlayerId: guessedPlayerId,
        actualGuessedRole: actualGuessedRole,
        isCorrect: true,
        nextSearcherPlayerId: guessedPlayerId,
        nextSearcherRole: targetRole,
        nextTargetRole: followingTarget,
      );
      return RankGuessResolution(
        outcome: outcome,
        updatedAssignments: Map<String, RoleType>.unmodifiable(updatedAssignments),
        updatedConfirmedPlayerIds: Set<String>.unmodifiable(updatedConfirmed),
        nextSearcherPlayerId: guessedPlayerId,
        nextSearcherRole: targetRole,
        nextTargetRole: followingTarget,
      );
    }

    // Wrong guess: swap cards between searcher and guessed player!
    updatedAssignments[searcherId] = actualGuessedRole;
    updatedAssignments[guessedPlayerId] = searcherRole;

    final outcome = GuessOutcome(
      searcherPlayerId: searcherId,
      searcherRole: searcherRole,
      targetRole: targetRole,
      guessedPlayerId: guessedPlayerId,
      actualGuessedRole: actualGuessedRole,
      isCorrect: false,
      nextSearcherPlayerId: guessedPlayerId,
      nextSearcherRole: searcherRole,
      nextTargetRole: targetRole,
    );

    return RankGuessResolution(
      outcome: outcome,
      updatedAssignments: Map<String, RoleType>.unmodifiable(updatedAssignments),
      updatedConfirmedPlayerIds: Set<String>.unmodifiable(updatedConfirmed),
      nextSearcherPlayerId: guessedPlayerId,
      nextSearcherRole: searcherRole,
      nextTargetRole: targetRole,
    );
  }
}
