import { randomBytes } from 'node:crypto';
import {
  BotDifficulty,
  BotPersonality,
  InternalGuessOutcome,
  PublicGuessOutcome,
  RoleType,
  RoomPlayer,
  RoomRecord,
} from '../models/types.js';
import { ROLES_BY_PLAYER_COUNT } from './roleConfig.js';

const BOT_NAMES: readonly string[] = [
  'Royal Warrior',
  'Palace Guardian',
  'Clever Minister',
  'Shadow Thief',
  'Royal Detective',
  'Crown Sentinel',
  'Mystic Vizier',
  'Silver Falcon',
  'Saffron Sage',
  'Ruby Archer',
];

const BOT_AVATARS: readonly string[] = [
  'senapati',
  'soldier',
  'mantri',
  'thief',
  'police',
  'rajkumar',
  'iron_man',
  'batman',
];

const PERSONALITY_ROTATION: readonly BotPersonality[] = [
  'analytical',
  'confident',
  'tricky',
  'cautious',
  'random',
];

export interface SanitizedBotSwapEvent {
  searcherPlayerId: string;
  searcherRole: RoleType;
  targetRole: RoleType;
  guessedPlayerId: string;
  isCorrect: boolean;
  privateReceivedRoleForBot: RoleType | null;
  privateGivenRoleByTargetBot: RoleType | null;
}

/** Strictly sanitized view so server bots only reason from legal public info + own card. */
export interface ServerBotKnowledgeView {
  botPlayerId: string;
  ownRole: RoleType | null;
  players: RoomPlayer[];
  publicRajaPlayerId: string | null;
  confirmedRoles: Record<string, RoleType>;
  currentSearcherPlayerId: string;
  currentSearcherRole: RoleType;
  targetRole: RoleType;
  eligibleTargets: RoomPlayer[];
  events: SanitizedBotSwapEvent[];
  difficulty: BotDifficulty;
  personality: BotPersonality;
}

export function normalizeBotDifficulty(raw: unknown): BotDifficulty {
  if (raw === 'easy' || raw === 'medium' || raw === 'hard') {
    return raw;
  }
  return 'medium';
}

export function thinkingDelayMsForBot(bot: RoomPlayer): number {
  const diff = bot.botDifficulty ?? 'medium';
  const base = diff === 'easy' ? 1900 : diff === 'hard' ? 2800 : 2400;
  const mult =
    bot.botPersonality === 'confident'
      ? 0.85
      : bot.botPersonality === 'cautious'
        ? 1.2
        : bot.botPersonality === 'analytical'
          ? 1.15
          : bot.botPersonality === 'random'
            ? 0.8
            : 0.95;
  return Math.round(base * mult);
}

export function createFillerBotPlayer(params: {
  seatIndex: number;
  botSlotIndex: number;
  difficulty: BotDifficulty;
  existingPlayers: RoomPlayer[];
}): RoomPlayer {
  const usedNames = new Set(
    params.existingPlayers.map((p) => p.displayName.toLowerCase()),
  );
  const usedAvatars = new Set(params.existingPlayers.map((p) => p.avatarId));

  let displayName = `Royal Bot ${params.botSlotIndex + 1}`;
  for (let offset = 0; offset < BOT_NAMES.length; offset++) {
    const candidate = BOT_NAMES[(params.botSlotIndex + offset) % BOT_NAMES.length];
    if (!usedNames.has(candidate.toLowerCase())) {
      displayName = candidate;
      break;
    }
  }

  let avatarId = BOT_AVATARS[params.botSlotIndex % BOT_AVATARS.length];
  for (let offset = 0; offset < BOT_AVATARS.length; offset++) {
    const candidate = BOT_AVATARS[(params.botSlotIndex + offset) % BOT_AVATARS.length];
    if (!usedAvatars.has(candidate)) {
      avatarId = candidate;
      break;
    }
  }

  const suffix = randomBytes(4).toString('hex');
  const personality =
    PERSONALITY_ROTATION[params.botSlotIndex % PERSONALITY_ROTATION.length];

  return {
    id: `bot_${suffix}`,
    username: `ai_${displayName.toLowerCase().replace(/[^a-z0-9]+/g, '_')}`,
    displayName,
    avatarId,
    seatIndex: params.seatIndex,
    isHost: false,
    isReady: true,
    isConnected: true,
    isBot: true,
    botDifficulty: params.difficulty,
    botPersonality: personality,
    disconnectedAt: null,
    totalScore: 0,
    joinedAt: Date.now(),
  };
}

export function buildBotKnowledgeView(
  room: RoomRecord,
  botPlayer: RoomPlayer,
): ServerBotKnowledgeView {
  const rs = room.roundState;
  if (!rs || !rs.currentSearcherPlayerId || !rs.currentSearcherRole || !rs.targetRole) {
    throw new Error('Cannot build AI knowledge outside an active hunt.');
  }

  const confirmedRoles: Record<string, RoleType> = {};
  for (const pid of rs.confirmedPlayerIds) {
    const r = rs.assignments[pid];
    if (r) confirmedRoles[pid] = r;
  }

  let publicRajaPlayerId: string | null = null;
  for (const [pid, role] of Object.entries(rs.assignments)) {
    if (role === 'raja') {
      publicRajaPlayerId = pid;
      break;
    }
  }

  const events: SanitizedBotSwapEvent[] = rs.guessHistory.map(
    (outcome: InternalGuessOutcome | PublicGuessOutcome) => {
      const internal = outcome as InternalGuessOutcome;
      let privateReceivedRoleForBot: RoleType | null = null;
      let privateGivenRoleByTargetBot: RoleType | null = null;
      if (outcome.cardsSwapped) {
        if (outcome.searcherPlayerId === botPlayer.id) {
          privateReceivedRoleForBot = internal.actualGuessedRole ?? null;
        } else if (outcome.guessedPlayerId === botPlayer.id) {
          privateReceivedRoleForBot = outcome.searcherRole;
          privateGivenRoleByTargetBot = internal.actualGuessedRole ?? null;
        }
      }
      return {
        searcherPlayerId: outcome.searcherPlayerId,
        searcherRole: outcome.searcherRole,
        targetRole: outcome.targetRole,
        guessedPlayerId: outcome.guessedPlayerId,
        isCorrect: outcome.isCorrect,
        privateReceivedRoleForBot,
        privateGivenRoleByTargetBot,
      };
    },
  );

  const eligibleTargets = room.players.filter(
    (p) =>
      p.id !== botPlayer.id &&
      p.id !== rs.currentSearcherPlayerId &&
      !rs.confirmedPlayerIds.includes(p.id),
  );

  return {
    botPlayerId: botPlayer.id,
    ownRole: rs.assignments[botPlayer.id] ?? null,
    players: room.players,
    publicRajaPlayerId,
    confirmedRoles,
    currentSearcherPlayerId: rs.currentSearcherPlayerId,
    currentSearcherRole: rs.currentSearcherRole,
    targetRole: rs.targetRole,
    eligibleTargets,
    events,
    difficulty: botPlayer.botDifficulty ?? room.settings.botDifficulty ?? 'medium',
    personality: botPlayer.botPersonality ?? 'analytical',
  };
}

export function decideBotTargetPlayerId(view: ServerBotKnowledgeView): string {
  const targets = view.eligibleTargets;
  if (targets.length === 0) {
    throw new Error('No eligible targets remain for bot guess.');
  }
  if (targets.length === 1) {
    return targets[0].id;
  }

  const activeRoles = [...(ROLES_BY_PLAYER_COUNT[view.players.length] ?? ROLES_BY_PLAYER_COUNT[4])];
  const excludedRoles = new Map<string, Set<RoleType>>();
  const trackedKnown = new Map<string, RoleType>();
  const failedGuesses = new Map<string, number>();

  for (const p of view.players) {
    excludedRoles.set(p.id, new Set<RoleType>());
    failedGuesses.set(p.id, 0);
  }

  for (const ev of view.events) {
    if (ev.isCorrect) {
      trackedKnown.set(ev.searcherPlayerId, ev.searcherRole);
      trackedKnown.set(ev.guessedPlayerId, ev.targetRole);
      continue;
    }

    const oldS = new Set(excludedRoles.get(ev.searcherPlayerId) ?? []);
    const oldG = new Set(excludedRoles.get(ev.guessedPlayerId) ?? []);
    oldG.add(ev.targetRole);
    oldG.add(ev.searcherRole);

    failedGuesses.set(
      ev.searcherPlayerId,
      (failedGuesses.get(ev.searcherPlayerId) ?? 0) + 1,
    );

    excludedRoles.set(ev.searcherPlayerId, oldG);
    excludedRoles.set(ev.guessedPlayerId, oldS);

    trackedKnown.set(ev.guessedPlayerId, ev.searcherRole);
    if (ev.privateReceivedRoleForBot && ev.searcherPlayerId === view.botPlayerId) {
      trackedKnown.set(ev.searcherPlayerId, ev.privateReceivedRoleForBot);
    } else if (ev.privateGivenRoleByTargetBot && ev.guessedPlayerId === view.botPlayerId) {
      trackedKnown.set(ev.searcherPlayerId, ev.privateGivenRoleByTargetBot);
    } else {
      trackedKnown.delete(ev.searcherPlayerId);
    }
  }

  for (const [pid, role] of Object.entries(view.confirmedRoles)) {
    trackedKnown.set(pid, role);
  }
  if (view.ownRole) {
    trackedKnown.set(view.botPlayerId, view.ownRole);
  }
  trackedKnown.set(view.currentSearcherPlayerId, view.currentSearcherRole);

  const takenRoles = new Set<RoleType>(trackedKnown.values());
  const possibleByPlayer = new Map<string, Set<RoleType>>();
  for (const p of view.players) {
    const known = trackedKnown.get(p.id);
    if (known) {
      possibleByPlayer.set(p.id, new Set([known]));
    } else {
      const candidates = activeRoles.filter(
        (r) => !takenRoles.has(r) && !(excludedRoles.get(p.id)?.has(r) ?? false),
      );
      possibleByPlayer.set(
        p.id,
        new Set(candidates.length > 0 ? candidates : activeRoles),
      );
    }
  }

  let changed = true;
  while (changed) {
    changed = false;
    for (const role of activeRoles) {
      const holders = view.players
        .filter((p) => possibleByPlayer.get(p.id)?.has(role))
        .map((p) => p.id);
      if (holders.length === 1 && !trackedKnown.has(holders[0])) {
        const sole = holders[0];
        trackedKnown.set(sole, role);
        possibleByPlayer.set(sole, new Set([role]));
        for (const p of view.players) {
          if (p.id !== sole) {
            possibleByPlayer.get(p.id)?.delete(role);
          }
        }
        changed = true;
      }
    }
  }

  const targetRole = view.targetRole;
  const hasPossible = targets.some((t) => possibleByPlayer.get(t.id)?.has(targetRole));

  const weights = targets.map((candidate, idx) => {
    const known = trackedKnown.get(candidate.id);
    const possibleCount = Math.max(1, possibleByPlayer.get(candidate.id)?.size ?? 4);
    const canHold = possibleByPlayer.get(candidate.id)?.has(targetRole) ?? true;
    const fails = failedGuesses.get(candidate.id) ?? 0;

    let weight = 1.0;
    if (view.difficulty === 'easy') {
      if (known && known !== targetRole) weight *= 0.45;
    } else if (view.difficulty === 'medium') {
      if (known === targetRole) weight = 6.5;
      else if (known && known !== targetRole) weight = 0.14;
      else if (hasPossible && !canHold) weight = 0.18;
      else weight = 1.4 / (1 + fails * 0.35);
    } else {
      if (known === targetRole) weight = 45.0;
      else if (known && known !== targetRole) weight = 0.02;
      else if (hasPossible && !canHold) weight = 0.03;
      else weight = 6.0 / possibleCount;
    }

    if (view.personality === 'analytical') weight *= 1.35 / possibleCount;
    else if (view.personality === 'tricky') weight *= idx % 2 === 1 ? 1.15 : 0.92;
    else if (view.personality === 'cautious') weight *= possibleCount <= 2 ? 1.2 : 0.92;

    return Math.max(0.01, weight);
  });

  if (view.difficulty === 'hard' && view.personality === 'analytical') {
    const maxW = Math.max(...weights);
    return targets[weights.indexOf(maxW)].id;
  }

  const total = weights.reduce((a, b) => a + b, 0);
  let roll = Math.random() * total;
  for (let i = 0; i < targets.length; i++) {
    roll -= weights[i];
    if (roll <= 0) return targets[i].id;
  }
  return targets[targets.length - 1].id;
}
