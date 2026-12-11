import {
  AuthoritativeRoundState,
  MatchResult,
  RankedPlayerResult,
  RoleType,
  RoomPlayer,
} from '../models/types.js';

export function buildMatchResult(
  players: RoomPlayer[],
  roundState: AuthoritativeRoundState,
): MatchResult {
  if (players.length === 0) {
    throw new Error('Cannot build match result with no players.');
  }

  const sorted = [...players].sort((a, b) => {
    const scoreCmp = b.totalScore - a.totalScore;
    if (scoreCmp !== 0) return scoreCmp;
    return a.seatIndex - b.seatIndex;
  });

  const highestScore = sorted[0].totalScore;
  const winnerIds = sorted.filter((p) => p.totalScore === highestScore).map((p) => p.id);
  const lastAssignments: Record<string, RoleType> =
    roundState.latestRoundSummary?.finalAssignments ?? roundState.assignments;

  const rankings: RankedPlayerResult[] = [];
  let currentRank = 1;

  for (let i = 0; i < sorted.length; i += 1) {
    const p = sorted[i];
    if (i > 0 && p.totalScore < sorted[i - 1].totalScore) {
      currentRank = i + 1;
    }
    rankings.push({
      rank: currentRank,
      playerId: p.id,
      displayName: p.displayName,
      username: p.username,
      avatarId: p.avatarId,
      totalScore: p.totalScore,
      lastRoundRole: lastAssignments[p.id] ?? null,
      isWinner: p.totalScore === highestScore,
    });
  }

  return {
    rankings,
    winnerIds,
    roundsPlayed:
      roundState.roundHistory.length > 0 ? roundState.roundHistory.length : roundState.roundNumber,
    hasSharedWinners: winnerIds.length > 1,
  };
}
