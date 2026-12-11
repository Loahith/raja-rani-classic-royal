import '../constants/game_constants.dart';
import '../models/player.dart';
import '../models/role.dart';
import '../models/round_models.dart';

/// Output of scoring a completed round.
class RoundScoringResult {
  const RoundScoringResult({
    required this.updatedPlayers,
    required this.summary,
  });

  final List<Player> updatedPlayers;
  final RoundSummary summary;
}

/// Calculates round points from final held roles (after all swaps) and updates totals.
class ScoringService {
  const ScoringService();

  /// Returns exact Stage 1 default points for [role] given [thiefCaught].
  int pointsForRole(RoleType role, {required bool thiefCaught}) {
    final fixedPoints = GameConstants.fixedRolePoints[role];
    if (fixedPoints != null) {
      return fixedPoints;
    }

    switch (role) {
      case RoleType.police:
        return thiefCaught ? GameConstants.policeCatchPoints : 0;
      case RoleType.thief:
        return thiefCaught ? 0 : GameConstants.thiefEscapePoints;
      case RoleType.raja:
      case RoleType.rani:
      case RoleType.rajkumar:
      case RoleType.mantri:
      case RoleType.senapati:
      case RoleType.soldier:
        throw StateError('Missing fixed score configuration for $role.');
    }
  }

  /// Calculates scores for all players using [finalAssignments] after all swaps.
  RoundScoringResult scoreRound({
    required int roundNumber,
    required List<Player> players,
    required Map<String, RoleType> finalAssignments,
    required List<GuessOutcome> guessHistory,
    required bool thiefCaught,
  }) {
    final updatedPlayers = <Player>[];
    final playerScores = <PlayerRoundScore>[];

    for (final player in players) {
      final role = finalAssignments[player.id];
      if (role == null) {
        throw StateError('Missing assigned role for player ${player.id}.');
      }

      final earned = pointsForRole(role, thiefCaught: thiefCaught);
      final newTotal = player.totalScore + earned;

      updatedPlayers.add(player.copyWith(totalScore: newTotal));
      playerScores.add(
        PlayerRoundScore(
          playerId: player.id,
          playerName: player.name,
          role: role,
          pointsEarned: earned,
          cumulativeScore: newTotal,
        ),
      );
    }

    final summary = RoundSummary(
      roundNumber: roundNumber,
      finalAssignments: Map<String, RoleType>.unmodifiable(finalAssignments),
      guessHistory: List<GuessOutcome>.unmodifiable(guessHistory),
      thiefCaught: thiefCaught,
      playerScores: List<PlayerRoundScore>.unmodifiable(playerScores),
    );

    return RoundScoringResult(
      updatedPlayers: List<Player>.unmodifiable(updatedPlayers),
      summary: summary,
    );
  }
}
