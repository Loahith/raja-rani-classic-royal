import '../constants/game_constants.dart';
import '../models/bot_models.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../models/role.dart';

/// Round-scoped public deduction state constructed strictly from [BotKnowledgeView].
class BotRoundMemory {
  const BotRoundMemory({
    required this.possibleRolesByPlayer,
    required this.knownRolesByPlayer,
    required this.failedGuessCountForTarget,
  });

  final Map<String, Set<RoleType>> possibleRolesByPlayer;
  final Map<String, RoleType> knownRolesByPlayer;
  final Map<String, int> failedGuessCountForTarget;

  bool canPlayerHoldRole(String playerId, RoleType role) {
    final possible = possibleRolesByPlayer[playerId];
    if (possible == null) return false;
    return possible.contains(role);
  }

  RoleType? knownRoleOf(String playerId) => knownRolesByPlayer[playerId];
}

/// Builds sanitized [BotKnowledgeView] snapshots and analyzes public clues
/// (without ever reading third-party hidden roles).
class BotMemoryService {
  const BotMemoryService();

  /// Constructs a sanitized read-only knowledge view for [botPlayer].
  ///
  /// Only copies:
  /// - [botPlayer]'s own private card (`state.assignments[botPlayer.id]`)
  /// - Publicly revealed Raja (King)
  /// - Confirmed players from resolved guesses
  /// - Scrubbed public guess/swap events
  BotKnowledgeView buildKnowledgeView({
    required GameState state,
    required Player botPlayer,
  }) {
    final confirmedRoles = <String, RoleType>{};
    for (final playerId in state.confirmedPlayerIds) {
      final confirmedRole = state.assignments[playerId];
      if (confirmedRole != null) {
        confirmedRoles[playerId] = confirmedRole;
      }
    }

    final king = state.kingPlayer;
    final publicRajaPlayerId = (state.phase != GamePhase.chitSelection)
        ? king?.id
        : null;

    final publicGuessEvents = state.guessHistory.map((outcome) {
      // Only include a private swapped role if THIS bot directly saw it
      // during the swap (as searcher receiving target's card, or target
      // receiving searcher's known card).
      RoleType? privateReceived;
      RoleType? privateGivenByTarget;
      if (outcome.cardsSwapped) {
        if (outcome.searcherPlayerId == botPlayer.id) {
          privateReceived = outcome.actualGuessedRole;
        } else if (outcome.guessedPlayerId == botPlayer.id) {
          privateReceived = outcome.searcherRole;
          // Strictly the bot's own previous card that it just handed to searcherPlayerId.
          privateGivenByTarget = outcome.actualGuessedRole;
        }
      }

      return BotPublicGuessEvent(
        searcherPlayerId: outcome.searcherPlayerId,
        searcherRole: outcome.searcherRole,
        targetRole: outcome.targetRole,
        guessedPlayerId: outcome.guessedPlayerId,
        isCorrect: outcome.isCorrect,
        privateReceivedRoleForBot: privateReceived,
        privateGivenRoleByTargetBot: privateGivenByTarget,
      );
    }).toList(growable: false);

    final eligibleTargets = state.players
        .where(
          (p) =>
              p.id != botPlayer.id &&
              p.id != state.currentSearcherPlayerId &&
              !state.confirmedPlayerIds.contains(p.id),
        )
        .toList(growable: false);

    final profile = botPlayer.botProfile ??
        const BotProfile(
          difficulty: BotDifficulty.medium,
          personality: BotPersonality.analytical,
        );

    return BotKnowledgeView(
      botPlayerId: botPlayer.id,
      ownRole: state.assignments[botPlayer.id],
      players: state.players,
      roundNumber: state.roundNumber,
      targetRounds: state.targetRounds,
      dealerIndex: state.dealerIndex,
      publicRajaPlayerId: publicRajaPlayerId,
      confirmedRoles: Map<String, RoleType>.unmodifiable(confirmedRoles),
      currentSearcherPlayerId:
          state.currentSearcherPlayerId ?? botPlayer.id,
      currentSearcherRole:
          state.currentSearcherRole ?? state.assignments[botPlayer.id] ?? RoleType.raja,
      targetRole: state.targetRole ?? RoleType.thief,
      eligibleTargets: List<Player>.unmodifiable(eligibleTargets),
      publicGuessEvents: List<BotPublicGuessEvent>.unmodifiable(publicGuessEvents),
      difficulty: profile.difficulty,
      personality: profile.personality,
    );
  }

  /// Derives candidate role possibilities and swap tracking from [view].
  BotRoundMemory analyze(BotKnowledgeView view) {
    final activeRoles = GameConstants.rolesByPlayerCount[view.playerCount] ??
        GameConstants.rolesByPlayerCount[GameConstants.minPlayers]!;
    final roleSet = activeRoles.toSet();

    final excludedRoles = <String, Set<RoleType>>{
      for (final p in view.players) p.id: <RoleType>{},
    };
    final trackedKnown = <String, RoleType>{};
    final failedGuessCount = <String, int>{
      for (final p in view.players) p.id: 0,
    };

    // Chronologically replay public guess/swap events so exclusions travel with swapped cards.
    for (final event in view.publicGuessEvents) {
      if (event.isCorrect) {
        trackedKnown[event.searcherPlayerId] = event.searcherRole;
        trackedKnown[event.guessedPlayerId] = event.targetRole;
        continue;
      }

      // Wrong guess: guessedPlayer did NOT hold targetRole before swap, nor searcherRole.
      final oldSearcherExcl = Set<RoleType>.from(
        excludedRoles[event.searcherPlayerId] ?? const {},
      );
      final oldGuessedExcl = Set<RoleType>.from(
        excludedRoles[event.guessedPlayerId] ?? const {},
      );
      oldGuessedExcl.add(event.targetRole);
      oldGuessedExcl.add(event.searcherRole);

      // Track repeat failed guesses against the receiving player.
      failedGuessCount[event.searcherPlayerId] =
          (failedGuessCount[event.searcherPlayerId] ?? 0) + 1;

      // Cards physically swapped places!
      // - guessedPlayer now holds event.searcherRole (publicly visible!).
      // - searcher now holds guessedPlayer's previous card, inheriting its exclusions.
      excludedRoles[event.searcherPlayerId] = oldGuessedExcl;
      excludedRoles[event.guessedPlayerId] = oldSearcherExcl;

      trackedKnown[event.guessedPlayerId] = event.searcherRole;
      if (event.privateReceivedRoleForBot != null &&
          event.searcherPlayerId == view.botPlayerId) {
        trackedKnown[event.searcherPlayerId] = event.privateReceivedRoleForBot!;
      } else if (event.privateGivenRoleByTargetBot != null &&
          event.guessedPlayerId == view.botPlayerId) {
        trackedKnown[event.searcherPlayerId] = event.privateGivenRoleByTargetBot!;
      } else {
        trackedKnown.remove(event.searcherPlayerId);
      }
    }

    // Apply current authoritative public/self facts.
    if (view.publicRajaPlayerId != null &&
        view.confirmedRoles.containsKey(view.publicRajaPlayerId)) {
      trackedKnown[view.publicRajaPlayerId!] = RoleType.raja;
    }
    for (final entry in view.confirmedRoles.entries) {
      trackedKnown[entry.key] = entry.value;
    }
    if (view.ownRole != null) {
      trackedKnown[view.botPlayerId] = view.ownRole!;
    }
    trackedKnown[view.currentSearcherPlayerId] = view.currentSearcherRole;

    // Eliminate every known role from all other players' candidate sets.
    final takenRoles = trackedKnown.values.toSet();
    final possibleByPlayer = <String, Set<RoleType>>{};

    for (final p in view.players) {
      final known = trackedKnown[p.id];
      if (known != null) {
        possibleByPlayer[p.id] = {known};
      } else {
        final candidates = Set<RoleType>.from(roleSet)
          ..removeAll(takenRoles)
          ..removeAll(excludedRoles[p.id] ?? const {});
        possibleByPlayer[p.id] = candidates.isEmpty ? Set<RoleType>.from(roleSet) : candidates;
      }
    }

    // Simple constraint propagation: if only 1 player can hold a role, lock it.
    var changed = true;
    while (changed) {
      changed = false;
      for (final role in activeRoles) {
        final holders = possibleByPlayer.entries
            .where((e) => e.value.contains(role))
            .map((e) => e.key)
            .toList(growable: false);
        if (holders.length == 1) {
          final soleId = holders.first;
          if (!trackedKnown.containsKey(soleId)) {
            trackedKnown[soleId] = role;
            possibleByPlayer[soleId] = {role};
            for (final other in view.players) {
              if (other.id != soleId) {
                possibleByPlayer[other.id]?.remove(role);
              }
            }
            changed = true;
          }
        }
      }
    }

    return BotRoundMemory(
      possibleRolesByPlayer: possibleByPlayer.map(
        (k, v) => MapEntry(k, Set<RoleType>.unmodifiable(v)),
      ),
      knownRolesByPlayer: Map<String, RoleType>.unmodifiable(trackedKnown),
      failedGuessCountForTarget: Map<String, int>.unmodifiable(failedGuessCount),
    );
  }
}
