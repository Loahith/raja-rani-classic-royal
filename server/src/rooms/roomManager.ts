import {
  buildBotKnowledgeView,
  createFillerBotPlayer,
  decideBotTargetPlayerId,
  normalizeBotDifficulty,
} from '../game/botEngine.js';
import { GameEngine } from '../game/gameEngine.js';
import {
  createDefaultRoomSettings,
  MAX_PLAYERS,
  MIN_PLAYERS,
  validateAndNormalizeSettings,
} from '../game/roleConfig.js';
import { TimerService } from '../game/timerService.js';
import {
  AuthenticatedUser,
  BotDifficulty,
  PrivatePlayerState,
  PublicGameState,
  RoomPlayer,
  RoomRecord,
  RoomSettings,
} from '../models/types.js';
import {
  generateUniqueRoomCode,
  isValidRoomCodeFormat,
  normalizeRoomCode,
} from './roomCodeGenerator.js';

export class RoomError extends Error {
  constructor(
    public readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = 'RoomError';
  }
}

export interface RoomActionResult {
  room: RoomRecord;
  publicState: PublicGameState;
  privateStates: Map<string, PrivatePlayerState>;
  hostChangedTo?: RoomPlayer | null;
  replacedSocketId?: string | null;
}

export class RoomManager {
  private readonly rooms = new Map<string, RoomRecord>();
  private readonly userRoomIndex = new Map<string, string>(); // userId -> roomCode
  private readonly gameEngine = new GameEngine();
  private readonly timerService: TimerService;
  private readonly roomIdleTtlMs: number;
  private readonly reconnectGraceMs: number;

  constructor(options?: {
    timerService?: TimerService;
    roomIdleTtlMs?: number;
    reconnectGraceMs?: number;
  }) {
    this.timerService = options?.timerService ?? new TimerService();
    this.roomIdleTtlMs = options?.roomIdleTtlMs ?? 30 * 60 * 1000;
    this.reconnectGraceMs = options?.reconnectGraceMs ?? 5 * 60 * 1000;
  }

  get activeRoomCount(): number {
    return this.rooms.size;
  }

  getRoom(roomCode: string): RoomRecord | undefined {
    return this.rooms.get(normalizeRoomCode(roomCode));
  }

  getRoomCodeForUser(userId: string): string | undefined {
    return this.userRoomIndex.get(userId);
  }

  createRoom(
    user: AuthenticatedUser,
    socketId: string,
    rawSettings?: Partial<RoomSettings>,
  ): RoomActionResult {
    // If user already holds a seat in another active room, remove/leave cleanly first
    const existingCode = this.userRoomIndex.get(user.userId);
    if (existingCode) {
      this.leaveRoom(user.userId);
    }

    const settingsValidation = validateAndNormalizeSettings(rawSettings, createDefaultRoomSettings());
    if (!settingsValidation.valid) {
      throw new RoomError('INVALID_SETTINGS', settingsValidation.error);
    }

    const code = generateUniqueRoomCode(new Set(this.rooms.keys()));
    const now = Date.now();

    const hostPlayer: RoomPlayer = {
      id: user.userId,
      username: user.username,
      displayName: user.displayName,
      avatarId: user.avatarId,
      seatIndex: 0,
      isHost: true,
      isReady: true,
      isConnected: true,
      disconnectedAt: null,
      totalScore: 0,
      joinedAt: now,
    };

    const room: RoomRecord = {
      code,
      status: 'waiting',
      hostPlayerId: user.userId,
      settings: settingsValidation.settings,
      players: [hostPlayer],
      stateVersion: 1,
      roundState: null,
      createdAt: now,
      lastActivityAt: now,
      activeSocketsByUserId: new Map([[user.userId, socketId]]),
    };

    this.rooms.set(code, room);
    this.userRoomIndex.set(user.userId, code);

    return this.buildActionResult(room);
  }

  joinRoom(
    user: AuthenticatedUser,
    socketId: string,
    rawCode: string,
  ): RoomActionResult {
    if (!isValidRoomCodeFormat(rawCode)) {
      throw new RoomError(
        'INVALID_ROOM_CODE',
        'Please enter a valid 6-character room code.',
      );
    }
    const code = normalizeRoomCode(rawCode);
    const room = this.rooms.get(code);

    if (!room || room.status === 'closed') {
      throw new RoomError('ROOM_NOT_FOUND', 'Room not found or has expired.');
    }

    if (this.isRoomExpired(room)) {
      this.closeRoom(code);
      throw new RoomError('ROOM_EXPIRED', 'This room has expired due to inactivity.');
    }

    // Check if player is already a member of THIS room (reconnect / re-join)
    const existingPlayer = room.players.find((p) => p.id === user.userId);
    if (existingPlayer) {
      return this.reconnectPlayer(user, socketId, code);
    }

    // If user is in a different room, leave that room first
    const otherRoomCode = this.userRoomIndex.get(user.userId);
    if (otherRoomCode && otherRoomCode !== code) {
      this.leaveRoom(user.userId);
    }

    if (room.status !== 'waiting' && room.status !== 'ready') {
      throw new RoomError(
        'MATCH_ALREADY_STARTED',
        'Match has already started in this room.',
      );
    }

    if (room.players.length >= MAX_PLAYERS) {
      // If a real human joins while filler bots occupy slots, replace the last bot cleanly.
      const lastBotIdx = [...room.players]
        .reverse()
        .findIndex((p) => p.isBot === true);
      if (lastBotIdx >= 0) {
        const removeIdx = room.players.length - 1 - lastBotIdx;
        room.players.splice(removeIdx, 1);
        room.players = room.players.map((p, idx) => ({ ...p, seatIndex: idx }));
      } else {
        throw new RoomError(
          'ROOM_FULL',
          `This room is full (maximum ${MAX_PLAYERS} players).`,
        );
      }
    }

    const now = Date.now();
    const player: RoomPlayer = {
      id: user.userId,
      username: user.username,
      displayName: user.displayName,
      avatarId: user.avatarId,
      seatIndex: room.players.length,
      isHost: false,
      isReady: false,
      isConnected: true,
      disconnectedAt: null,
      totalScore: 0,
      joinedAt: now,
    };

    room.players.push(player);
    room.activeSocketsByUserId.set(user.userId, socketId);
    room.stateVersion += 1;
    room.lastActivityAt = now;
    this.syncLobbyRoomStatus(room);
    this.userRoomIndex.set(user.userId, code);

    return this.buildActionResult(room);
  }

  reconnectPlayer(
    user: AuthenticatedUser,
    socketId: string,
    rawCode?: string,
  ): RoomActionResult {
    const targetCode = rawCode ? normalizeRoomCode(rawCode) : this.userRoomIndex.get(user.userId);
    if (!targetCode) {
      throw new RoomError('NO_ACTIVE_ROOM', 'No active room session found to reconnect.');
    }
    const room = this.rooms.get(targetCode);
    if (!room || room.status === 'closed') {
      this.userRoomIndex.delete(user.userId);
      throw new RoomError('ROOM_EXPIRED', 'The previous room has closed or expired.');
    }

    const player = room.players.find((p) => p.id === user.userId);
    if (!player) {
      throw new RoomError('NOT_IN_ROOM', 'You are no longer a member of this room.');
    }

    const previousSocketId = room.activeSocketsByUserId.get(user.userId) ?? null;
    const replacedSocketId =
      previousSocketId && previousSocketId !== socketId ? previousSocketId : null;

    player.isConnected = true;
    player.disconnectedAt = null;
    player.username = user.username;
    player.displayName = user.displayName;
    player.avatarId = user.avatarId;

    room.activeSocketsByUserId.set(user.userId, socketId);
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    this.syncLobbyRoomStatus(room);

    return {
      ...this.buildActionResult(room),
      replacedSocketId,
    };
  }

  setPlayerReady(userId: string, ready: boolean): RoomActionResult {
    const room = this.requireUserRoom(userId);
    if (room.status !== 'waiting' && room.status !== 'ready') {
      throw new RoomError('INVALID_PHASE', 'Readiness cannot be changed after match start.');
    }
    const player = room.players.find((p) => p.id === userId);
    if (!player) {
      throw new RoomError('NOT_IN_ROOM', 'Player not found in room.');
    }
    player.isReady = ready;
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    this.syncLobbyRoomStatus(room);
    return this.buildActionResult(room);
  }

  updateSettings(userId: string, patch: Partial<RoomSettings>): RoomActionResult {
    const room = this.requireUserRoom(userId);
    if (room.hostPlayerId !== userId) {
      throw new RoomError('FORBIDDEN', 'Only the room host can update match settings.');
    }
    if (room.status !== 'waiting' && room.status !== 'ready') {
      throw new RoomError('SETTINGS_LOCKED', 'Match settings are locked once the game begins.');
    }
    const validation = validateAndNormalizeSettings(patch, room.settings);
    if (!validation.valid) {
      throw new RoomError('INVALID_SETTINGS', validation.error);
    }
    room.settings = validation.settings;
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    return this.buildActionResult(room);
  }

  fillWithBots(
    userId: string,
    options?: { targetCount?: number },
  ): RoomActionResult {
    const room = this.requireUserRoom(userId);
    if (room.hostPlayerId !== userId) {
      throw new RoomError('FORBIDDEN', 'Only the room host can manage filler bots.');
    }
    if (room.status !== 'waiting' && room.status !== 'ready') {
      throw new RoomError('INVALID_PHASE', 'Cannot change bots after the match starts.');
    }

    const difficulty = normalizeBotDifficulty('medium');
    const defaultTarget = Math.max(MIN_PLAYERS, room.players.length);
    const rawTarget = options?.targetCount ?? defaultTarget;
    const targetCount = Math.max(
      MIN_PLAYERS,
      Math.min(MAX_PLAYERS, Math.floor(rawTarget)),
    );

    // Remove excess bots from the end if reducing table size, keeping humans untouched.
    while (room.players.length > targetCount) {
      let lastBotIdx = -1;
      for (let i = room.players.length - 1; i >= 0; i--) {
        if (room.players[i].isBot) {
          lastBotIdx = i;
          break;
        }
      }
      if (lastBotIdx < 0) break;
      room.players.splice(lastBotIdx, 1);
    }

    // Add filler bots up to targetCount.
    let botSlotIndex = room.players.filter((p) => p.isBot).length;
    while (room.players.length < targetCount) {
      const bot = createFillerBotPlayer({
        seatIndex: room.players.length,
        botSlotIndex,
        difficulty,
        existingPlayers: room.players,
      });
      room.players.push(bot);
      botSlotIndex++;
    }

    room.players = room.players.map((p, idx) => ({
      ...p,
      seatIndex: idx,
      ...(p.isBot ? { botDifficulty: difficulty, isReady: true, isConnected: true } : {}),
    }));

    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    this.syncLobbyRoomStatus(room);
    return this.buildActionResult(room);
  }

  addFillerBot(userId: string): RoomActionResult {
    const room = this.requireUserRoom(userId);
    if (room.hostPlayerId !== userId) {
      throw new RoomError('FORBIDDEN', 'Only the room host can add filler bots.');
    }
    if (room.status !== 'waiting' && room.status !== 'ready') {
      throw new RoomError('INVALID_PHASE', 'Cannot add bots after the match starts.');
    }
    if (room.players.length >= MAX_PLAYERS) {
      throw new RoomError(
        'ROOM_FULL',
        `This room is full (maximum ${MAX_PLAYERS} players).`,
      );
    }

    const effectiveDiff = normalizeBotDifficulty('medium');

    const botSlotIndex = room.players.filter((p) => p.isBot).length;
    const bot = createFillerBotPlayer({
      seatIndex: room.players.length,
      botSlotIndex,
      difficulty: effectiveDiff,
      existingPlayers: room.players,
    });
    room.players.push(bot);
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    this.syncLobbyRoomStatus(room);
    return this.buildActionResult(room);
  }

  removeFillerBot(userId: string, botId?: string): RoomActionResult {
    const room = this.requireUserRoom(userId);
    if (room.hostPlayerId !== userId) {
      throw new RoomError('FORBIDDEN', 'Only the room host can remove filler bots.');
    }
    if (room.status !== 'waiting' && room.status !== 'ready') {
      throw new RoomError('INVALID_PHASE', 'Cannot remove bots after the match starts.');
    }

    let removeIdx = -1;
    if (botId) {
      removeIdx = room.players.findIndex((p) => p.id === botId && p.isBot === true);
    } else {
      for (let i = room.players.length - 1; i >= 0; i--) {
        if (room.players[i].isBot) {
          removeIdx = i;
          break;
        }
      }
    }

    if (removeIdx < 0) {
      throw new RoomError('BOT_NOT_FOUND', 'No AI filler bot found to remove.');
    }

    room.players.splice(removeIdx, 1);
    room.players = room.players.map((p, idx) => ({ ...p, seatIndex: idx }));
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    this.syncLobbyRoomStatus(room);
    return this.buildActionResult(room);
  }

  startMatch(
    userId: string,
    onTimeoutCallback: (result: RoomActionResult) => void,
  ): RoomActionResult {
    const room = this.requireUserRoom(userId);
    if (room.hostPlayerId !== userId) {
      throw new RoomError('FORBIDDEN', 'Only the host can start the match.');
    }
    if (room.status === 'starting' || room.status === 'playing') {
      throw new RoomError('ALREADY_STARTED', 'The match has already started.');
    }
    if (room.players.length < MIN_PLAYERS || room.players.length > MAX_PLAYERS) {
      throw new RoomError(
        'INVALID_PLAYER_COUNT',
        `Between ${MIN_PLAYERS} and ${MAX_PLAYERS} players are required to start.`,
      );
    }
    if (room.players.some((p) => !p.isConnected)) {
      throw new RoomError(
        'PLAYERS_DISCONNECTED',
        'All players must be connected before starting the match.',
      );
    }
    if (room.players.some((p) => !p.isReady)) {
      throw new RoomError(
        'PLAYERS_NOT_READY',
        'All players must mark Ready before starting the match.',
      );
    }

    room.status = 'starting';
    this.gameEngine.startMatch(room);
    this.scheduleTimerIfNeeded(room, onTimeoutCallback);
    return this.buildActionResult(room);
  }

  beginRankHunt(
    userId: string,
    onTimeoutCallback: (result: RoomActionResult) => void,
  ): RoomActionResult {
    const room = this.requireUserRoom(userId);
    try {
      this.gameEngine.beginRankHunt(room, userId);
    } catch (err) {
      throw new RoomError('INVALID_ACTION', err instanceof Error ? err.message : String(err));
    }
    this.scheduleTimerIfNeeded(room, onTimeoutCallback);
    return this.buildActionResult(room);
  }

  submitGuess(userId: string, guessedPlayerId: string): RoomActionResult {
    const room = this.requireUserRoom(userId);
    try {
      this.gameEngine.submitGuess(room, userId, guessedPlayerId);
    } catch (err) {
      throw new RoomError('INVALID_GUESS', err instanceof Error ? err.message : String(err));
    }
    return this.buildActionResult(room);
  }

  executeBotTurn(roomCode: string): RoomActionResult | null {
    const room = this.getRoom(roomCode);
    const rs = room?.roundState;
    if (!room || room.status === 'closed' || !rs || rs.phase !== 'rank_hunt') {
      return null;
    }

    const searcher = room.players.find((p) => p.id === rs.currentSearcherPlayerId);
    if (!searcher || !searcher.isBot) {
      return null;
    }

    const view = buildBotKnowledgeView(room, searcher);
    const guessedPlayerId = decideBotTargetPlayerId(view);
    this.gameEngine.submitGuess(room, searcher.id, guessedPlayerId);
    return this.buildActionResult(room);
  }

  autoContinueFeedback(roomCode: string): RoomActionResult | null {
    const room = this.getRoom(roomCode);
    const rs = room?.roundState;
    if (!room || room.status === 'closed' || !rs || rs.phase !== 'guess_feedback') {
      return null;
    }

    const lastSearcherId = rs.latestGuess?.searcherPlayerId;
    if (!lastSearcherId) return null;
    const searcher = room.players.find((p) => p.id === lastSearcherId);
    if (!searcher) {
      return null;
    }

    this.gameEngine.continueAfterFeedback(room, searcher.id);
    if (room.roundState?.phase === 'round_result') {
      this.timerService.clearTimer(room.code);
    }
    return this.buildActionResult(room);
  }

  autoContinueBotFeedback(roomCode: string): RoomActionResult | null {
    const room = this.getRoom(roomCode);
    const rs = room?.roundState;
    if (!room || room.status === 'closed' || !rs || rs.phase !== 'guess_feedback') {
      return null;
    }

    const lastSearcherId = rs.latestGuess?.searcherPlayerId;
    if (!lastSearcherId) return null;
    const searcher = room.players.find((p) => p.id === lastSearcherId);
    if (!searcher || !searcher.isBot) {
      return null;
    }

    this.gameEngine.continueAfterFeedback(room, searcher.id);
    if (room.roundState?.phase === 'round_result') {
      this.timerService.clearTimer(room.code);
    }
    return this.buildActionResult(room);
  }

  continueAfterFeedback(userId: string): RoomActionResult {
    const room = this.requireUserRoom(userId);
    try {
      this.gameEngine.continueAfterFeedback(room, userId);
    } catch (err) {
      throw new RoomError('INVALID_ACTION', err instanceof Error ? err.message : String(err));
    }
    if (room.roundState?.phase === 'round_result') {
      this.timerService.clearTimer(room.code);
    }
    return this.buildActionResult(room);
  }

  startNextRound(
    userId: string,
    onTimeoutCallback: (result: RoomActionResult) => void,
  ): RoomActionResult {
    const room = this.requireUserRoom(userId);
    try {
      this.gameEngine.startNextRound(room, userId);
    } catch (err) {
      throw new RoomError('INVALID_ACTION', err instanceof Error ? err.message : String(err));
    }
    this.scheduleTimerIfNeeded(room, onTimeoutCallback);
    return this.buildActionResult(room);
  }

  finishMatch(userId: string): RoomActionResult {
    const room = this.requireUserRoom(userId);
    try {
      this.gameEngine.finishMatch(room, userId);
    } catch (err) {
      throw new RoomError('INVALID_ACTION', err instanceof Error ? err.message : String(err));
    }
    this.timerService.clearTimer(room.code);
    return this.buildActionResult(room);
  }

  returnToLobby(userId: string): RoomActionResult {
    const room = this.requireUserRoom(userId);
    if (room.hostPlayerId !== userId) {
      throw new RoomError('FORBIDDEN', 'Only the host can return the room to the lobby.');
    }
    this.timerService.clearTimer(room.code);
    room.roundState = null;
    room.players = room.players.map((p) => ({
      ...p,
      totalScore: 0,
      isReady: p.id === room.hostPlayerId || p.isBot === true,
    }));
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    this.syncLobbyRoomStatus(room);
    return this.buildActionResult(room);
  }

  getStateSnapshotForUser(userId: string): RoomActionResult {
    const room = this.requireUserRoom(userId);
    return this.buildActionResult(room);
  }

  leaveRoom(userId: string): RoomActionResult | null {
    const code = this.userRoomIndex.get(userId);
    if (!code) return null;
    const room = this.rooms.get(code);
    this.userRoomIndex.delete(userId);
    if (!room) return null;

    const departingIndex = room.players.findIndex((p) => p.id === userId);
    if (departingIndex === -1) return null;

    room.players.splice(departingIndex, 1);
    room.activeSocketsByUserId.delete(userId);

    if (room.players.length === 0 || !room.players.some((p) => !p.isBot)) {
      this.closeRoom(code);
      return null;
    }

    // Re-index seatIndex deterministically
    room.players = room.players.map((p, idx) => ({ ...p, seatIndex: idx }));

    let hostChangedTo: RoomPlayer | null = null;
    if (room.hostPlayerId === userId) {
      hostChangedTo = this.migrateHost(room);
    }

    // If a round was actively underway and player count dropped below minimum, cleanly end match/lobby
    if (
      (room.status === 'playing' || room.status === 'starting') &&
      room.players.length < MIN_PLAYERS
    ) {
      this.timerService.clearTimer(room.code);
      room.roundState = null;
      room.players = room.players.map((p) => ({
        ...p,
        totalScore: 0,
        isReady: p.id === room.hostPlayerId || p.isBot === true,
      }));
      room.status = 'waiting';
    } else {
      this.syncLobbyRoomStatus(room);
    }

    room.stateVersion += 1;
    room.lastActivityAt = Date.now();

    return {
      ...this.buildActionResult(room),
      hostChangedTo,
    };
  }

  handleSocketDisconnect(
    userId: string,
    socketId: string,
  ): { result: RoomActionResult; hostChangedTo: RoomPlayer | null } | null {
    const code = this.userRoomIndex.get(userId);
    if (!code) return null;
    const room = this.rooms.get(code);
    if (!room || room.status === 'closed') return null;

    // Ignore stale socket disconnects if user already connected with a newer socket
    const activeSocketId = room.activeSocketsByUserId.get(userId);
    if (activeSocketId && activeSocketId !== socketId) {
      return null;
    }

    const player = room.players.find((p) => p.id === userId);
    if (!player) return null;

    player.isConnected = false;
    player.disconnectedAt = Date.now();
    room.activeSocketsByUserId.delete(userId);

    let hostChangedTo: RoomPlayer | null = null;
    if (room.hostPlayerId === userId) {
      hostChangedTo = this.migrateHost(room);
    }

    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    this.syncLobbyRoomStatus(room);

    return {
      result: this.buildActionResult(room),
      hostChangedTo,
    };
  }

  cleanupExpiredRooms(now: number = Date.now()): string[] {
    const expiredCodes: string[] = [];
    for (const [code, room] of this.rooms.entries()) {
      const hasConnected = room.players.some((p) => !p.isBot && p.isConnected);
      const idleDuration = now - room.lastActivityAt;

      if (idleDuration >= this.roomIdleTtlMs) {
        expiredCodes.push(code);
        continue;
      }

      if (!hasConnected) {
        const humanDisconnects = room.players
          .filter((p) => !p.isBot)
          .map((p) => p.disconnectedAt ?? room.lastActivityAt);
        const latestDisconnect = humanDisconnects.length > 0
          ? Math.max(...humanDisconnects)
          : room.lastActivityAt;
        if (now - latestDisconnect >= this.reconnectGraceMs) {
          expiredCodes.push(code);
        }
      }
    }

    for (const code of expiredCodes) {
      this.closeRoom(code);
    }
    return expiredCodes;
  }

  closeAllRooms(): void {
    for (const code of [...this.rooms.keys()]) {
      this.closeRoom(code);
    }
    this.timerService.clearAll();
  }

  private closeRoom(code: string): void {
    const room = this.rooms.get(code);
    if (!room) return;
    this.timerService.clearTimer(code);
    room.status = 'closed';
    for (const player of room.players) {
      if (this.userRoomIndex.get(player.id) === code) {
        this.userRoomIndex.delete(player.id);
      }
    }
    this.rooms.delete(code);
  }

  private isRoomExpired(room: RoomRecord, now: number = Date.now()): boolean {
    return now - room.lastActivityAt >= this.roomIdleTtlMs;
  }

  private migrateHost(room: RoomRecord): RoomPlayer | null {
    const nextHost =
      room.players.find((p) => !p.isBot && p.isConnected) ??
      room.players.find((p) => !p.isBot) ??
      null;
    if (!nextHost) return null;

    room.hostPlayerId = nextHost.id;
    room.players = room.players.map((p) => ({
      ...p,
      isHost: p.id === nextHost.id,
      isReady: p.id === nextHost.id ? true : p.isReady,
    }));
    return room.players.find((p) => p.id === nextHost.id) ?? null;
  }

  private syncLobbyRoomStatus(room: RoomRecord): void {
    if (room.roundState !== null) return;
    const canStart =
      room.players.length >= MIN_PLAYERS &&
      room.players.length <= MAX_PLAYERS &&
      room.players.every((p) => p.isConnected && p.isReady);
    room.status = canStart ? 'ready' : 'waiting';
  }

  private scheduleTimerIfNeeded(
    room: RoomRecord,
    onTimeoutCallback: (result: RoomActionResult) => void,
  ): void {
    const rs = room.roundState;
    const duration = room.settings.turnTimerSeconds;
    if (!rs || !duration) {
      this.timerService.clearTimer(room.code);
      return;
    }

    // Start round timer when rank_hunt starts (or reuse existing deadline if already running in same round)
    if (rs.phase === 'rank_hunt' && rs.timerDeadlineAt === null) {
      const { startedAt, deadlineAt } = this.timerService.startTimer(
        room.code,
        duration,
        () => {
          const changed = this.gameEngine.handleRoundTimeout(room);
          if (changed) {
            onTimeoutCallback(this.buildActionResult(room));
          }
        },
      );
      rs.timerStartedAt = startedAt;
      rs.timerDeadlineAt = deadlineAt;
    }
  }

  private requireUserRoom(userId: string): RoomRecord {
    const code = this.userRoomIndex.get(userId);
    if (!code) {
      throw new RoomError('NOT_IN_ROOM', 'You are not currently in an online room.');
    }
    const room = this.rooms.get(code);
    if (!room || room.status === 'closed') {
      this.userRoomIndex.delete(userId);
      throw new RoomError('ROOM_NOT_FOUND', 'Room no longer exists.');
    }
    return room;
  }

  private buildActionResult(room: RoomRecord): RoomActionResult {
    const publicState = this.gameEngine.serializePublicState(room);
    const privateStates = new Map<string, PrivatePlayerState>();
    for (const player of room.players) {
      privateStates.set(
        player.id,
        this.gameEngine.serializePrivateState(room, player.id),
      );
    }
    return { room, publicState, privateStates };
  }
}
