import {
  InternalGuessOutcome,
  RoleType,
  RoomPlayer,
} from '../models/types.js';
import { performCardSwap } from './cardSwap.js';
import { ROLE_ORDER, ROLES_BY_PLAYER_COUNT } from './roleConfig.js';

export function rankChainForPlayerCount(playerCount: number): RoleType[] {
  const roles = ROLES_BY_PLAYER_COUNT[playerCount];
  if (!roles) {
    throw new Error(`Unsupported player count: ${playerCount}`);
  }
  return [...roles].sort((a, b) => ROLE_ORDER[a] - ROLE_ORDER[b]);
}

export function nextRoleAfter(playerCount: number, role: RoleType): RoleType | null {
  const chain = rankChainForPlayerCount(playerCount);
  const idx = chain.indexOf(role);
  if (idx < 0 || idx + 1 >= chain.length) {
    return null;
  }
  return chain[idx + 1];
}

export function findPlayerWithRole(
  assignments: Record<string, RoleType>,
  role: RoleType,
): string | null {
  for (const [playerId, assignedRole] of Object.entries(assignments)) {
    if (assignedRole === role) {
      return playerId;
    }
  }
  return null;
}

export interface GuessResolution {
  outcome: InternalGuessOutcome;
  updatedAssignments: Record<string, RoleType>;
  updatedConfirmedPlayerIds: string[];
  nextSearcherPlayerId: string | null;
  nextSearcherRole: RoleType | null;
  nextTargetRole: RoleType | null;
}

export function resolveRankGuess(params: {
  players: RoomPlayer[];
  assignments: Record<string, RoleType>;
  confirmedPlayerIds: string[];
  currentSearcherPlayerId: string | null;
  currentSearcherRole: RoleType | null;
  targetRole: RoleType | null;
  actingUserId: string;
  guessedPlayerId: string;
}): GuessResolution {
  const {
    players,
    assignments,
    confirmedPlayerIds,
    currentSearcherPlayerId,
    currentSearcherRole,
    targetRole,
    actingUserId,
    guessedPlayerId,
  } = params;

  if (!currentSearcherPlayerId || !currentSearcherRole || !targetRole) {
    throw new Error('Active rank hunt state is incomplete.');
  }
  if (actingUserId !== currentSearcherPlayerId) {
    throw new Error('It is not your turn to guess.');
  }
  if (guessedPlayerId === currentSearcherPlayerId) {
    throw new Error('You cannot guess yourself.');
  }
  if (confirmedPlayerIds.includes(guessedPlayerId)) {
    throw new Error('Cannot target a player whose rank is already confirmed.');
  }

  const actualGuessedRole = assignments[guessedPlayerId];
  if (!actualGuessedRole) {
    throw new Error('Selected target is not in this round.');
  }

  const isCorrect = actualGuessedRole === targetRole;
  const updatedConfirmed = [...confirmedPlayerIds];

  if (isCorrect) {
    if (!updatedConfirmed.includes(currentSearcherPlayerId)) {
      updatedConfirmed.push(currentSearcherPlayerId);
    }

    const followingTarget = nextRoleAfter(players.length, targetRole);
    if (!followingTarget) {
      // Police found Thief — chain complete
      if (!updatedConfirmed.includes(guessedPlayerId)) {
        updatedConfirmed.push(guessedPlayerId);
      }
      return {
        outcome: {
          searcherPlayerId: currentSearcherPlayerId,
          searcherRole: currentSearcherRole,
          targetRole,
          guessedPlayerId,
          actualGuessedRole,
          revealedGuessedRole: actualGuessedRole,
          isCorrect: true,
          cardsSwapped: false,
          nextSearcherPlayerId: null,
          nextSearcherRole: null,
          nextTargetRole: null,
        },
        updatedAssignments: { ...assignments },
        updatedConfirmedPlayerIds: updatedConfirmed,
        nextSearcherPlayerId: null,
        nextSearcherRole: null,
        nextTargetRole: null,
      };
    }

    return {
      outcome: {
        searcherPlayerId: currentSearcherPlayerId,
        searcherRole: currentSearcherRole,
        targetRole,
        guessedPlayerId,
        actualGuessedRole,
        revealedGuessedRole: actualGuessedRole,
        isCorrect: true,
        cardsSwapped: false,
        nextSearcherPlayerId: guessedPlayerId,
        nextSearcherRole: targetRole,
        nextTargetRole: followingTarget,
      },
      updatedAssignments: { ...assignments },
      updatedConfirmedPlayerIds: updatedConfirmed,
      nextSearcherPlayerId: guessedPlayerId,
      nextSearcherRole: targetRole,
      nextTargetRole: followingTarget,
    };
  }

  // Wrong guess -> swap cards between searcher and guessed player!
  // Never reveal the wrong guessed role in public outcome (`revealedGuessedRole: null`).
  const updatedAssignments = performCardSwap(
    players,
    assignments,
    currentSearcherPlayerId,
    guessedPlayerId,
  );

  return {
    outcome: {
      searcherPlayerId: currentSearcherPlayerId,
      searcherRole: currentSearcherRole,
      targetRole,
      guessedPlayerId,
      actualGuessedRole,
      revealedGuessedRole: null,
      isCorrect: false,
      cardsSwapped: true,
      nextSearcherPlayerId: guessedPlayerId,
      nextSearcherRole: currentSearcherRole,
      nextTargetRole: targetRole,
    },
    updatedAssignments,
    updatedConfirmedPlayerIds: updatedConfirmed,
    nextSearcherPlayerId: guessedPlayerId,
    nextSearcherRole: currentSearcherRole,
    nextTargetRole: targetRole,
  };
}
