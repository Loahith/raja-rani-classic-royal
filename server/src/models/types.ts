export type RoleType =
  | 'raja'
  | 'rani'
  | 'rajkumar'
  | 'mantri'
  | 'senapati'
  | 'soldier'
  | 'police'
  | 'thief';

export type RoomStatus =
  | 'waiting'
  | 'ready'
  | 'starting'
  | 'playing'
  | 'round_finished'
  | 'match_finished'
  | 'closed';

export type OnlineGamePhase =
  | 'lobby'
  | 'role_reveal'
  | 'rank_hunt'
  | 'guess_feedback'
  | 'round_result'
  | 'match_result';

export type BotDifficulty = 'easy' | 'medium' | 'hard';

export type BotPersonality =
  | 'confident'
  | 'cautious'
  | 'tricky'
  | 'analytical'
  | 'random';

export interface ScoringConfig {
  raja: number;
  rani: number;
  rajkumar: number;
  mantri: number;
  senapati: number;
  soldier: number;
  policeCatch: number;
  thiefEscape: number;
}

export interface RoomSettings {
  targetRounds: number;
  turnTimerSeconds: 60 | 120 | 180 | null;
  useCustomScoring: boolean;
  scoring: ScoringConfig;
  botDifficulty?: BotDifficulty;
}

export interface AuthenticatedUser {
  userId: string;
  email: string | null;
  username: string;
  displayName: string;
  avatarId: string;
}

export interface RoomPlayer {
  id: string; // Authoritative Supabase user UUID or `bot_<hex>`
  username: string;
  displayName: string;
  avatarId: string;
  seatIndex: number;
  isHost: boolean;
  isReady: boolean;
  isConnected: boolean;
  isBot?: boolean;
  botDifficulty?: BotDifficulty;
  botPersonality?: BotPersonality;
  disconnectedAt: number | null;
  totalScore: number;
  joinedAt: number;
}

export interface PublicGuessOutcome {
  searcherPlayerId: string;
  searcherRole: RoleType;
  targetRole: RoleType;
  guessedPlayerId: string;
  /** Only populated when `isCorrect` is true, or when the card is publicly known (`raja`). Never leaks secret unrevealed roles. */
  revealedGuessedRole: RoleType | null;
  isCorrect: boolean;
  cardsSwapped: boolean;
  timedOut?: boolean;
  nextSearcherPlayerId: string | null;
  nextSearcherRole: RoleType | null;
  nextTargetRole: RoleType | null;
}

export interface InternalGuessOutcome extends PublicGuessOutcome {
  actualGuessedRole: RoleType;
}

export interface PlayerRoundScore {
  playerId: string;
  playerName: string;
  avatarId: string;
  role: RoleType;
  pointsEarned: number;
  cumulativeScore: number;
}

export interface RoundSummary {
  roundNumber: number;
  finalAssignments: Record<string, RoleType>;
  guessHistory: PublicGuessOutcome[];
  thiefCaught: boolean;
  timedOut: boolean;
  playerScores: PlayerRoundScore[];
}

export interface RankedPlayerResult {
  rank: number;
  playerId: string;
  displayName: string;
  username: string;
  avatarId: string;
  totalScore: number;
  lastRoundRole: RoleType | null;
  isWinner: boolean;
}

export interface MatchResult {
  rankings: RankedPlayerResult[];
  winnerIds: string[];
  roundsPlayed: number;
  hasSharedWinners: boolean;
}

export interface TimerSnapshot {
  enabled: boolean;
  durationSeconds: number | null;
  startedAt: number | null;
  deadlineAt: number | null;
  serverNow: number;
}

export interface AuthoritativeRoundState {
  roundNumber: number;
  dealerIndex: number;
  phase: OnlineGamePhase;
  /** Strictly server-only until `round_result` / `match_result`. Never serialized into public room snapshots. */
  assignments: Record<string, RoleType>;
  confirmedPlayerIds: string[];
  currentSearcherPlayerId: string | null;
  currentSearcherRole: RoleType | null;
  targetRole: RoleType | null;
  latestGuess: InternalGuessOutcome | null;
  guessHistory: InternalGuessOutcome[];
  latestRoundSummary: RoundSummary | null;
  roundHistory: RoundSummary[];
  lastWinnerMatchResult: MatchResult | null;
  timerStartedAt: number | null;
  timerDeadlineAt: number | null;
}

export interface PublicGameState {
  roomCode: string;
  roomStatus: RoomStatus;
  phase: OnlineGamePhase;
  stateVersion: number;
  hostPlayerId: string;
  settings: RoomSettings;
  players: RoomPlayer[];
  roundNumber: number;
  targetRounds: number;
  dealerIndex: number;
  /** Publicly known Raja player ID once round starts (`isPublicAfterChits`). */
  kingPlayerId: string | null;
  confirmedPlayerIds: string[];
  /** Roles ONLY for players whose rank is already publicly confirmed during the hunt (e.g. Raja, or found ranks). */
  confirmedRoles: Record<string, RoleType>;
  currentSearcherPlayerId: string | null;
  currentSearcherRole: RoleType | null;
  targetRole: RoleType | null;
  latestGuess: PublicGuessOutcome | null;
  latestRoundSummary: RoundSummary | null;
  matchResult: MatchResult | null;
  timer: TimerSnapshot;
}

export interface PrivatePlayerState {
  roomCode: string;
  playerId: string;
  stateVersion: number;
  roundNumber: number;
  myRole: RoleType | null;
  isMyTurn: boolean;
  mustFindRole: RoleType | null;
  instruction: string | null;
}

export interface RoomRecord {
  code: string;
  status: RoomStatus;
  hostPlayerId: string;
  settings: RoomSettings;
  players: RoomPlayer[];
  stateVersion: number;
  roundState: AuthoritativeRoundState | null;
  createdAt: number;
  lastActivityAt: number;
  activeSocketsByUserId: Map<string, string>;
}
