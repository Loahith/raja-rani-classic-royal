import '../models/game_state.dart';
import '../models/player.dart';
import '../models/round_models.dart';

/// Computes final rankings and single or shared winners without saving history.
class MatchResultManager {
  const MatchResultManager();

  /// Produces [MatchResult] sorted by highest score, handling ties cleanly.
  MatchResult buildMatchResult(GameState state) {
    if (state.players.isEmpty) {
      throw StateError('Cannot build match result with no players.');
    }

    final sortedPlayers = List<Player>.from(state.players)
      ..sort((a, b) {
        final scoreCompare = b.totalScore.compareTo(a.totalScore);
        if (scoreCompare != 0) return scoreCompare;
        return a.seatIndex.compareTo(b.seatIndex);
      });

    final highestScore = sortedPlayers.first.totalScore;
    final winners = sortedPlayers
        .where((player) => player.totalScore == highestScore)
        .toList(growable: false);

    final lastAssignments =
        state.latestRoundSummary?.finalAssignments ?? state.assignments;

    final rankings = <RankedPlayerResult>[];
    var currentRank = 1;

    for (var i = 0; i < sortedPlayers.length; i++) {
      final player = sortedPlayers[i];
      if (i > 0 && player.totalScore < sortedPlayers[i - 1].totalScore) {
        currentRank = i + 1;
      }

      rankings.add(
        RankedPlayerResult(
          rank: currentRank,
          player: player,
          lastRoundRole: lastAssignments[player.id],
          isWinner: player.totalScore == highestScore,
        ),
      );
    }

    return MatchResult(
      rankings: List<RankedPlayerResult>.unmodifiable(rankings),
      winners: List<Player>.unmodifiable(winners),
      roundsPlayed: state.roundHistory.isNotEmpty
          ? state.roundHistory.length
          : state.roundNumber,
    );
  }
}
