import 'player.dart';
import 'role.dart';

/// Outcome of a single rank-chain guess (correct match or card swap).
class GuessOutcome {
  const GuessOutcome({
    required this.searcherPlayerId,
    required this.searcherRole,
    required this.targetRole,
    required this.guessedPlayerId,
    required this.actualGuessedRole,
    required this.isCorrect,
    this.nextSearcherPlayerId,
    this.nextSearcherRole,
    this.nextTargetRole,
  });

  final String searcherPlayerId;
  final RoleType searcherRole;
  final RoleType targetRole;
  final String guessedPlayerId;
  final RoleType actualGuessedRole;
  final bool isCorrect;
  final String? nextSearcherPlayerId;
  final RoleType? nextSearcherRole;
  final RoleType? nextTargetRole;

  bool get cardsSwapped => !isCorrect;
}

/// Per-player breakdown for a completed round based on final cards held.
class PlayerRoundScore {
  const PlayerRoundScore({
    required this.playerId,
    required this.playerName,
    required this.role,
    required this.pointsEarned,
    required this.cumulativeScore,
  });

  final String playerId;
  final String playerName;
  final RoleType role;
  final int pointsEarned;
  final int cumulativeScore;
}

/// Complete immutable summary of a finished round.
class RoundSummary {
  const RoundSummary({
    required this.roundNumber,
    required this.finalAssignments,
    required this.guessHistory,
    required this.thiefCaught,
    required this.playerScores,
  });

  final int roundNumber;
  final Map<String, RoleType> finalAssignments;
  final List<GuessOutcome> guessHistory;
  final bool thiefCaught;
  final List<PlayerRoundScore> playerScores;

  int get totalSwaps =>
      guessHistory.where((guess) => guess.cardsSwapped).length;
}

/// Ranked entry on the final match podium.
class RankedPlayerResult {
  const RankedPlayerResult({
    required this.rank,
    required this.player,
    required this.lastRoundRole,
    required this.isWinner,
  });

  final int rank;
  final Player player;
  final RoleType? lastRoundRole;
  final bool isWinner;
}

/// Final outcome computed at match end (not persisted in Stage 1).
class MatchResult {
  const MatchResult({
    required this.rankings,
    required this.winners,
    required this.roundsPlayed,
  });

  final List<RankedPlayerResult> rankings;
  final List<Player> winners;
  final int roundsPlayed;

  bool get hasSharedWinners => winners.length > 1;
}
