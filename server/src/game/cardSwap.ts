import { RoleType, RoomPlayer } from '../models/types.js';
import { assertUniqueRoleAssignments } from './roleAssignment.js';

/**
 * Performs the authoritative Stage 3 card swap when an incorrect guess occurs.
 * Swaps roles between `searcherId` and `guessedPlayerId` and verifies role bijection.
 */
export function performCardSwap(
  players: RoomPlayer[],
  assignments: Record<string, RoleType>,
  searcherId: string,
  guessedPlayerId: string,
): Record<string, RoleType> {
  const searcherRole = assignments[searcherId];
  const guessedRole = assignments[guessedPlayerId];

  if (!searcherRole || !guessedRole) {
    throw new Error('Cannot swap roles: missing role ownership.');
  }
  if (searcherId === guessedPlayerId) {
    throw new Error('Cannot swap a player role with themselves.');
  }

  const updated: Record<string, RoleType> = {
    ...assignments,
    [searcherId]: guessedRole,
    [guessedPlayerId]: searcherRole,
  };

  assertUniqueRoleAssignments(players, updated);
  return updated;
}
