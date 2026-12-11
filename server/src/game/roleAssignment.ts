import { randomInt } from 'node:crypto';
import { RoleType, RoomPlayer } from '../models/types.js';
import { MAX_PLAYERS, MIN_PLAYERS, ROLES_BY_PLAYER_COUNT } from './roleConfig.js';

export function createShuffledRoles(playerCount: number): RoleType[] {
  const baseRoles = ROLES_BY_PLAYER_COUNT[playerCount];
  if (!baseRoles) {
    throw new Error(`Player count must be between ${MIN_PLAYERS} and ${MAX_PLAYERS}.`);
  }
  const copy = [...baseRoles];
  // Cryptographic Fisher-Yates shuffle
  for (let i = copy.length - 1; i > 0; i -= 1) {
    const j = randomInt(0, i + 1);
    const temp = copy[i];
    copy[i] = copy[j];
    copy[j] = temp;
  }
  return copy;
}

export function assignRolesToPlayers(players: RoomPlayer[]): Record<string, RoleType> {
  const roles = createShuffledRoles(players.length);
  const assignments: Record<string, RoleType> = {};
  for (let i = 0; i < players.length; i += 1) {
    assignments[players[i].id] = roles[i];
  }
  assertUniqueRoleAssignments(players, assignments);
  return assignments;
}

export function assertUniqueRoleAssignments(
  players: RoomPlayer[],
  assignments: Record<string, RoleType>,
): void {
  const expected = new Set(ROLES_BY_PLAYER_COUNT[players.length] ?? []);
  if (Object.keys(assignments).length !== players.length) {
    throw new Error('Role assignment count mismatch.');
  }
  const seen = new Set<RoleType>();
  for (const player of players) {
    const role = assignments[player.id];
    if (!role || !expected.has(role) || seen.has(role)) {
      throw new Error(`Invalid or duplicate role assignment for player ${player.id}.`);
    }
    seen.add(role);
  }
}
