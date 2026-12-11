import {
  InternalGuessOutcome,
  PlayerRoundScore,
  PublicGuessOutcome,
  RoleType,
  RoomPlayer,
  RoundSummary,
  ScoringConfig,
} from '../models/types.js';
import { DEFAULT_SCORING } from './roleConfig.js';

export function pointsForRole(
  role: RoleType,
  thiefCaught: boolean,
  scoring: ScoringConfig = DEFAULT_SCORING,
): number {
  switch (role) {
    case 'raja':
      return scoring.raja;
    case 'rani':
      return scoring.rani;
    case 'rajkumar':
      return scoring.rajkumar;
    case 'mantri':
      return scoring.mantri;
    case 'senapati':
      return scoring.senapati;
    case 'soldier':
      return scoring.soldier;
    case 'police':
      return thiefCaught ? scoring.policeCatch : 0;
    case 'thief':
      return thiefCaught ? 0 : scoring.thiefEscape;
  }
}

export function sanitizeGuessOutcome(outcome: InternalGuessOutcome): PublicGuessOutcome {
  return {
    searcherPlayerId: outcome.searcherPlayerId,
    searcherRole: outcome.searcherRole,
    targetRole: outcome.targetRole,
    guessedPlayerId: outcome.guessedPlayerId,
    revealedGuessedRole: outcome.revealedGuessedRole,
    isCorrect: outcome.isCorrect,
    cardsSwapped: outcome.cardsSwapped,
    timedOut: outcome.timedOut,
    nextSearcherPlayerId: outcome.nextSearcherPlayerId,
    nextSearcherRole: outcome.nextSearcherRole,
    nextTargetRole: outcome.nextTargetRole,
  };
}

export function scoreRound(params: {
  roundNumber: number;
  players: RoomPlayer[];
  finalAssignments: Record<string, RoleType>;
  guessHistory: InternalGuessOutcome[];
  thiefCaught: boolean;
  timedOut: boolean;
  scoring: ScoringConfig;
}): { updatedPlayers: RoomPlayer[]; summary: RoundSummary } {
  const { roundNumber, players, finalAssignments, guessHistory, thiefCaught, timedOut, scoring } =
    params;

  const updatedPlayers: RoomPlayer[] = [];
  const playerScores: PlayerRoundScore[] = [];

  for (const player of players) {
    const role = finalAssignments[player.id];
    if (!role) {
      throw new Error(`Missing assigned role for player ${player.id}`);
    }
    const earned = pointsForRole(role, thiefCaught, scoring);
    const newTotal = player.totalScore + earned;
    updatedPlayers.push({
      ...player,
      totalScore: newTotal,
    });
    playerScores.push({
      playerId: player.id,
      playerName: player.displayName,
      avatarId: player.avatarId,
      role,
      pointsEarned: earned,
      cumulativeScore: newTotal,
    });
  }

  return {
    updatedPlayers,
    summary: {
      roundNumber,
      finalAssignments: { ...finalAssignments },
      guessHistory: guessHistory.map(sanitizeGuessOutcome),
      thiefCaught,
      timedOut,
      playerScores,
    },
  };
}
