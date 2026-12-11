import { RoleType, RoomSettings, ScoringConfig } from '../models/types.js';

export const MIN_PLAYERS = 4;
export const MAX_PLAYERS = 8;
export const MIN_ROUNDS = 1;
export const MAX_ROUNDS = 10;

export const ALLOWED_TIMERS: ReadonlyArray<60 | 120 | 180 | null> = [null, 60, 120, 180];

export const ROLE_ORDER: Record<RoleType, number> = {
  raja: 1,
  rani: 2,
  rajkumar: 3,
  mantri: 4,
  senapati: 5,
  soldier: 6,
  police: 7,
  thief: 8,
};

export const ROLE_LABELS: Record<RoleType, string> = {
  raja: 'Raja',
  rani: 'Rani',
  rajkumar: 'Rajkumar',
  mantri: 'Mantri',
  senapati: 'Senapati',
  soldier: 'Soldier',
  police: 'Police',
  thief: 'Thief',
};

/** Exact Stage 3 role lineups per player count. */
export const ROLES_BY_PLAYER_COUNT: Record<number, readonly RoleType[]> = {
  4: ['raja', 'rani', 'police', 'thief'],
  5: ['raja', 'rani', 'mantri', 'police', 'thief'],
  6: ['raja', 'rani', 'mantri', 'soldier', 'police', 'thief'],
  7: ['raja', 'rani', 'rajkumar', 'mantri', 'soldier', 'police', 'thief'],
  8: ['raja', 'rani', 'rajkumar', 'mantri', 'senapati', 'soldier', 'police', 'thief'],
};

export const DEFAULT_SCORING: ScoringConfig = {
  raja: 1000,
  rani: 500,
  rajkumar: 400,
  mantri: 300,
  senapati: 250,
  soldier: 200,
  policeCatch: 100,
  thiefEscape: 100,
};

export function createDefaultRoomSettings(): RoomSettings {
  return {
    targetRounds: 1,
    turnTimerSeconds: null,
    useCustomScoring: false,
    scoring: { ...DEFAULT_SCORING },
  };
}

export function validateAndNormalizeSettings(
  input: Partial<RoomSettings> | undefined,
  current?: RoomSettings,
): { valid: true; settings: RoomSettings } | { valid: false; error: string } {
  const base = current ?? createDefaultRoomSettings();
  const targetRounds =
    input?.targetRounds !== undefined ? Number(input.targetRounds) : base.targetRounds;

  if (!Number.isInteger(targetRounds) || targetRounds < MIN_ROUNDS || targetRounds > MAX_ROUNDS) {
    return {
      valid: false,
      error: `Rounds must be a whole number between ${MIN_ROUNDS} and ${MAX_ROUNDS}.`,
    };
  }

  const turnTimerSeconds =
    input?.turnTimerSeconds !== undefined ? input.turnTimerSeconds : base.turnTimerSeconds;
  if (!ALLOWED_TIMERS.includes(turnTimerSeconds)) {
    return {
      valid: false,
      error: 'Timer must be None, 1 minute, 2 minutes, or 3 minutes.',
    };
  }

  const useCustomScoring =
    input?.useCustomScoring !== undefined ? Boolean(input.useCustomScoring) : base.useCustomScoring;

  const rawScoring = input?.scoring ?? base.scoring;
  const scoring: ScoringConfig = useCustomScoring
    ? {
        raja: Number(rawScoring.raja ?? DEFAULT_SCORING.raja),
        rani: Number(rawScoring.rani ?? DEFAULT_SCORING.rani),
        rajkumar: Number(rawScoring.rajkumar ?? DEFAULT_SCORING.rajkumar),
        mantri: Number(rawScoring.mantri ?? DEFAULT_SCORING.mantri),
        senapati: Number(rawScoring.senapati ?? DEFAULT_SCORING.senapati),
        soldier: Number(rawScoring.soldier ?? DEFAULT_SCORING.soldier),
        policeCatch: Number(rawScoring.policeCatch ?? DEFAULT_SCORING.policeCatch),
        thiefEscape: Number(rawScoring.thiefEscape ?? DEFAULT_SCORING.thiefEscape),
      }
    : { ...DEFAULT_SCORING };

  for (const [key, val] of Object.entries(scoring)) {
    if (!Number.isInteger(val) || val < 0 || val > 100000) {
      return {
        valid: false,
        error: `Invalid score value for ${key}. Must be an integer between 0 and 100000.`,
      };
    }
  }

  return {
    valid: true,
    settings: {
      targetRounds,
      turnTimerSeconds,
      useCustomScoring,
      scoring,
    },
  };
}
