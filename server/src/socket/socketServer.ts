import { Server as HttpServer } from 'node:http';
import { Server, Socket } from 'socket.io';
import { ServerConfig } from '../config/env.js';
import { SlidingWindowRateLimiter } from '../middleware/rateLimiter.js';
import { thinkingDelayMsForBot } from '../game/botEngine.js';
import {
  SharedCustomCardEntry,
  validateSharedCardsPayload,
} from '../game/customCardValidator.js';
import {
  AuthenticatedUser,
  PrivatePlayerState,
  PublicGameState,
  RoomRecord,
  RoomSettings,
} from '../models/types.js';
import { RoomActionResult, RoomError, RoomManager } from '../rooms/roomManager.js';
import { JwtVerifierFn } from './authVerifier.js';

export interface AckResponse {
  ok: boolean;
  error?: string;
  code?: string;
  roomCode?: string;
  publicState?: PublicGameState;
  privateState?: PrivatePlayerState | null;
}

type AckCallback = (res: AckResponse) => void;

interface SocketData {
  user?: AuthenticatedUser;
}

const CREATE_RATE_RULE = { windowMs: 60_000, maxRequests: 6 };
const JOIN_RATE_RULE = { windowMs: 60_000, maxRequests: 15 };
const GUESS_RATE_RULE = { windowMs: 5_000, maxRequests: 10 };

export class MultiplayerSocketServer {
  public readonly io: Server;
  public readonly roomManager: RoomManager;
  private readonly rateLimiter = new SlidingWindowRateLimiter();
  private readonly cleanupHandle: NodeJS.Timeout;
  private readonly botTurnTimers = new Map<string, NodeJS.Timeout>();
  private readonly roomSharedCards = new Map<
    string,
    Map<string, { displayName: string; cards: SharedCustomCardEntry[] }>
  >();

  constructor(
    httpServer: HttpServer,
    private readonly config: ServerConfig,
    private readonly verifyJwt: JwtVerifierFn,
    roomManager?: RoomManager,
  ) {
    this.roomManager =
      roomManager ??
      new RoomManager({
        roomIdleTtlMs: config.roomIdleTtlMs,
        reconnectGraceMs: config.reconnectGraceMs,
      });

    this.io = new Server(httpServer, {
      maxHttpBufferSize: 5 * 1024 * 1024,
      cors: {
        origin: config.clientOrigins,
        methods: ['GET', 'POST'],
        credentials: true,
      },
      pingInterval: 20_000,
      pingTimeout: 25_000,
    });

    this.registerAuthMiddleware();
    this.registerConnectionHandlers();

    this.cleanupHandle = setInterval(() => {
      this.roomManager.cleanupExpiredRooms();
    }, config.cleanupIntervalMs);
    this.cleanupHandle.unref?.();
  }

  private registerAuthMiddleware(): void {
    this.io.use(async (socket, next) => {
      try {
        const authPayload = socket.handshake.auth as { token?: unknown } | undefined;
        const headerToken = socket.handshake.headers.authorization;
        const rawToken =
          typeof authPayload?.token === 'string'
            ? authPayload.token
            : typeof headerToken === 'string'
              ? headerToken
              : '';

        const user = await this.verifyJwt(rawToken);
        (socket.data as SocketData).user = user;
        next();
      } catch (err) {
        next(new Error(err instanceof Error ? err.message : 'Unauthorized'));
      }
    });
  }

  private registerConnectionHandlers(): void {
    this.io.on('connection', (socket) => {
      const user = (socket.data as SocketData).user;
      if (!user) {
        socket.disconnect(true);
        return;
      }

      // If this user already has an active room session (e.g., auto-reconnect on new socket), reattach cleanly
      const existingCode = this.roomManager.getRoomCodeForUser(user.userId);
      if (existingCode) {
        try {
          const result = this.roomManager.reconnectPlayer(user, socket.id, existingCode);
          this.disconnectReplacedSocket(result.replacedSocketId);
          socket.join(result.room.code);
          this.broadcastRoomState(result);
        } catch {
          // Room no longer active
        }
      }

      socket.on('room:create', (payload: unknown, ack?: AckCallback) => {
        try {
          const limit = this.rateLimiter.checkAndConsume(
            `create:${user.userId}`,
            CREATE_RATE_RULE,
          );
          if (!limit.allowed) {
            throw new RoomError('RATE_LIMITED', 'Too many rooms created recently. Please wait a moment.');
          }

          const rawSettings =
            payload && typeof payload === 'object'
              ? ((payload as { settings?: Partial<RoomSettings> }).settings ??
                  (payload as Partial<RoomSettings>))
              : undefined;

          const result = this.roomManager.createRoom(user, socket.id, rawSettings);
          socket.join(result.room.code);

          const myPrivate = result.privateStates.get(user.userId) ?? null;
          socket.emit('room:created', {
            roomCode: result.room.code,
            publicState: result.publicState,
          });
          this.broadcastRoomState(result);

          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: myPrivate,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:join', (payload: unknown, ack?: AckCallback) => {
        try {
          const ip = socket.handshake.address || 'unknown';
          const limitUser = this.rateLimiter.checkAndConsume(
            `join:user:${user.userId}`,
            JOIN_RATE_RULE,
          );
          const limitIp = this.rateLimiter.checkAndConsume(`join:ip:${ip}`, JOIN_RATE_RULE);
          if (!limitUser.allowed || !limitIp.allowed) {
            throw new RoomError(
              'RATE_LIMITED',
              'Too many room join attempts. Please wait a moment.',
            );
          }

          const roomCode =
            payload && typeof payload === 'object'
              ? String((payload as { roomCode?: unknown }).roomCode ?? '')
              : '';

          const result = this.roomManager.joinRoom(user, socket.id, roomCode);
          this.disconnectReplacedSocket(result.replacedSocketId);
          socket.join(result.room.code);

          const myPrivate = result.privateStates.get(user.userId) ?? null;
          const joinedPlayer = result.publicState.players.find((p) => p.id === user.userId);
          if (joinedPlayer) {
            socket.to(result.room.code).emit('room:playerJoined', {
              player: joinedPlayer,
            });
          }

          socket.emit('room:joined', {
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: myPrivate,
          });
          this.emitRoomSharedCardsToSocket(result.room.code, socket);
          this.broadcastRoomState(result);

          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: myPrivate,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('player:reconnect', (payload: unknown, ack?: AckCallback) => {
        try {
          const roomCode =
            payload && typeof payload === 'object' && (payload as { roomCode?: unknown }).roomCode
              ? String((payload as { roomCode?: unknown }).roomCode)
              : undefined;

          const result = this.roomManager.reconnectPlayer(user, socket.id, roomCode);
          this.disconnectReplacedSocket(result.replacedSocketId);
          socket.join(result.room.code);
          this.emitRoomSharedCardsToSocket(result.room.code, socket);
          this.broadcastRoomState(result);

          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:leave', (_payload: unknown, ack?: AckCallback) => {
        try {
          const prevCode = this.roomManager.getRoomCodeForUser(user.userId);
          const result = this.roomManager.leaveRoom(user.userId);
          if (prevCode) {
            socket.leave(prevCode);
            this.removeSharedCardsForUser(prevCode, user.userId, !result);
            this.io.to(prevCode).emit('room:playerLeft', { playerId: user.userId });
            if (!result) {
              this.clearBotTimer(prevCode);
            }
          }
          if (result) {
            if (result.hostChangedTo) {
              this.io.to(result.room.code).emit('room:hostChanged', {
                hostPlayerId: result.hostChangedTo.id,
                hostName: result.hostChangedTo.displayName,
              });
            }
            this.broadcastRoomState(result);
            this.scheduleBotStepIfNeeded(result.room);
          }
          ack?.({ ok: true });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:fillBots', (payload: unknown, ack?: AckCallback) => {
        try {
          const targetCount =
            payload &&
            typeof payload === 'object' &&
            typeof (payload as { targetCount?: unknown }).targetCount === 'number'
              ? (payload as { targetCount: number }).targetCount
              : undefined;
          const result = this.roomManager.fillWithBots(user.userId, {
            targetCount,
          });
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:addBot', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.addFillerBot(user.userId);
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:removeBot', (payload: unknown, ack?: AckCallback) => {
        try {
          const botId =
            payload &&
            typeof payload === 'object' &&
            typeof (payload as { botId?: unknown }).botId === 'string'
              ? (payload as { botId: string }).botId
              : undefined;

          const result = this.roomManager.removeFillerBot(user.userId, botId);
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:ready', (_payload: unknown, ack?: AckCallback) => {
        this.handleReadyToggle(socket, user, true, ack);
      });

      socket.on('room:unready', (_payload: unknown, ack?: AckCallback) => {
        this.handleReadyToggle(socket, user, false, ack);
      });

      socket.on('room:updateSettings', (payload: unknown, ack?: AckCallback) => {
        try {
          const rawSettings =
            payload && typeof payload === 'object'
              ? ((payload as { settings?: Partial<RoomSettings> }).settings ??
                  (payload as Partial<RoomSettings>))
              : {};

          const result = this.roomManager.updateSettings(user.userId, rawSettings);
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:startGame', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.startMatch(user.userId, (timeoutResult) => {
            this.handleTimerTimeoutBroadcast(timeoutResult);
          });
          this.io.to(result.room.code).emit('game:started', {
            roomCode: result.room.code,
            roundNumber: result.publicState.roundNumber,
          });
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('game:beginHunt', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.beginRankHunt(user.userId, (timeoutResult) => {
            this.handleTimerTimeoutBroadcast(timeoutResult);
          });
          this.io.to(result.room.code).emit('game:turnStarted', {
            searcherPlayerId: result.publicState.currentSearcherPlayerId,
            searcherRole: result.publicState.currentSearcherRole,
            targetRole: result.publicState.targetRole,
            timer: result.publicState.timer,
          });
          if (result.publicState.timer.enabled) {
            this.io.to(result.room.code).emit('game:timerUpdate', result.publicState.timer);
          }
          this.broadcastRoomState(result);
          this.scheduleBotStepIfNeeded(result.room);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'game:error', err, ack);
        }
      });

      socket.on('game:submitGuess', (payload: unknown, ack?: AckCallback) => {
        try {
          const limit = this.rateLimiter.checkAndConsume(
            `guess:${user.userId}`,
            GUESS_RATE_RULE,
          );
          if (!limit.allowed) {
            throw new RoomError('RATE_LIMITED', 'Action throttled. Please wait.');
          }

          const guessedPlayerId =
            payload && typeof payload === 'object'
              ? String((payload as { guessedPlayerId?: unknown }).guessedPlayerId ?? '')
              : '';

          const expectedVersion =
            payload &&
            typeof payload === 'object' &&
            typeof (payload as { stateVersion?: unknown }).stateVersion === 'number'
              ? (payload as { stateVersion: number }).stateVersion
              : null;

          if (expectedVersion !== null) {
            const roomCode = this.roomManager.getRoomCodeForUser(user.userId);
            const room = roomCode ? this.roomManager.getRoom(roomCode) : undefined;
            if (room && expectedVersion !== room.stateVersion) {
              throw new RoomError(
                'STALE_STATE',
                'Game state has already updated. Syncing latest state.',
              );
            }
          }

          const result = this.roomManager.submitGuess(user.userId, guessedPlayerId);
          const guess = result.publicState.latestGuess;
          if (guess) {
            this.io.to(result.room.code).emit('game:guessResult', guess);
            if (guess.cardsSwapped) {
              this.io.to(result.room.code).emit('game:cardSwap', {
                searcherPlayerId: guess.searcherPlayerId,
                guessedPlayerId: guess.guessedPlayerId,
                nextSearcherPlayerId: guess.nextSearcherPlayerId,
              });
            }
          }

          this.broadcastRoomState(result);
          this.scheduleBotStepIfNeeded(result.room);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'game:error', err, ack);
        }
      });

      socket.on('game:continue', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.continueAfterFeedback(user.userId);
          if (result.publicState.phase === 'round_result' && result.publicState.latestRoundSummary) {
            this.io.to(result.room.code).emit('game:roundResult', result.publicState.latestRoundSummary);
          } else if (result.publicState.phase === 'rank_hunt') {
            this.io.to(result.room.code).emit('game:turnStarted', {
              searcherPlayerId: result.publicState.currentSearcherPlayerId,
              searcherRole: result.publicState.currentSearcherRole,
              targetRole: result.publicState.targetRole,
              timer: result.publicState.timer,
            });
          }
          this.broadcastRoomState(result);
          this.scheduleBotStepIfNeeded(result.room);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'game:error', err, ack);
        }
      });

      socket.on('game:nextRound', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.startNextRound(user.userId, (timeoutResult) => {
            this.handleTimerTimeoutBroadcast(timeoutResult);
          });
          this.clearBotTimer(result.room.code);
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'game:error', err, ack);
        }
      });

      socket.on('game:finishMatch', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.finishMatch(user.userId);
          this.clearBotTimer(result.room.code);
          if (result.publicState.matchResult) {
            this.io.to(result.room.code).emit('game:matchResult', result.publicState.matchResult);
          }
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'game:error', err, ack);
        }
      });

      socket.on('room:returnToLobby', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.returnToLobby(user.userId);
          this.clearBotTimer(result.room.code);
          this.broadcastRoomState(result);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: result.privateStates.get(user.userId) ?? null,
          });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('room:shareCustomCards', (payload: unknown, ack?: AckCallback) => {
        try {
          const roomCode = this.roomManager.getRoomCodeForUser(user.userId);
          if (!roomCode) {
            throw new RoomError(
              'NOT_IN_ROOM',
              'Join an active room before sharing custom card portraits.',
            );
          }
          const result = this.roomManager.getStateSnapshotForUser(user.userId);
          const consent = Boolean(
            payload &&
              typeof payload === 'object' &&
              (payload as { consent?: unknown }).consent === true,
          );

          if (!consent) {
            this.removeSharedCardsForUser(roomCode, user.userId, false);
            ack?.({ ok: true, roomCode });
            return;
          }

          const rawCards =
            payload && typeof payload === 'object'
              ? (payload as { cards?: unknown }).cards
              : undefined;
          let validated: SharedCustomCardEntry[];
          try {
            validated = validateSharedCardsPayload(rawCards);
          } catch (err) {
            throw new RoomError(
              'INVALID_CUSTOM_CARDS',
              err instanceof Error ? err.message : 'Invalid custom cards payload.',
            );
          }

          let perRoom = this.roomSharedCards.get(roomCode);
          if (!perRoom) {
            perRoom = new Map();
            this.roomSharedCards.set(roomCode, perRoom);
          }
          if (validated.length === 0) {
            perRoom.delete(user.userId);
          } else {
            const senderName =
              result.publicState.players.find((p) => p.id === user.userId)
                ?.displayName ?? user.displayName;
            perRoom.set(user.userId, {
              displayName: senderName,
              cards: validated,
            });
          }

          this.broadcastRoomSharedCards(roomCode);
          ack?.({ ok: true, roomCode });
        } catch (err) {
          this.sendError(socket, 'room:error', err, ack);
        }
      });

      socket.on('game:requestState', (_payload: unknown, ack?: AckCallback) => {
        try {
          const result = this.roomManager.getStateSnapshotForUser(user.userId);
          const myPrivate = result.privateStates.get(user.userId) ?? null;
          socket.emit('game:state', result.publicState);
          if (myPrivate) {
            socket.emit('game:privateState', myPrivate);
          }
          this.emitRoomSharedCardsToSocket(result.room.code, socket);
          ack?.({
            ok: true,
            roomCode: result.room.code,
            publicState: result.publicState,
            privateState: myPrivate,
          });
        } catch (err) {
          this.sendError(socket, 'game:error', err, ack);
        }
      });

      socket.on('disconnect', () => {
        const update = this.roomManager.handleSocketDisconnect(user.userId, socket.id);
        if (!update) return;

        if (update.hostChangedTo) {
          this.io.to(update.result.room.code).emit('room:hostChanged', {
            hostPlayerId: update.hostChangedTo.id,
            hostName: update.hostChangedTo.displayName,
          });
        }
        this.broadcastRoomState(update.result);
      });
    });
  }

  private handleReadyToggle(
    socket: Socket,
    user: AuthenticatedUser,
    ready: boolean,
    ack?: AckCallback,
  ): void {
    try {
      const result = this.roomManager.setPlayerReady(user.userId, ready);
      this.broadcastRoomState(result);
      ack?.({
        ok: true,
        roomCode: result.room.code,
        publicState: result.publicState,
      });
    } catch (err) {
      this.sendError(socket, 'room:error', err, ack);
    }
  }

  private handleTimerTimeoutBroadcast(result: RoomActionResult): void {
    this.clearBotTimer(result.room.code);
    if (result.publicState.latestRoundSummary) {
      this.io.to(result.room.code).emit('game:roundResult', result.publicState.latestRoundSummary);
    }
    this.broadcastRoomState(result);
  }

  private clearBotTimer(roomCode: string): void {
    const existing = this.botTurnTimers.get(roomCode);
    if (existing) {
      clearTimeout(existing);
      this.botTurnTimers.delete(roomCode);
    }
  }

  private scheduleBotStepIfNeeded(room: RoomRecord): void {
    this.clearBotTimer(room.code);
    const rs = room.roundState;
    if (!rs || room.status === 'closed') return;

    if (rs.phase === 'rank_hunt' && rs.currentSearcherPlayerId) {
      const searcher = room.players.find((p) => p.id === rs.currentSearcherPlayerId);
      if (!searcher || !searcher.isBot) return;

      const delayMs = thinkingDelayMsForBot(searcher);
      const handle = setTimeout(() => {
        this.botTurnTimers.delete(room.code);
        try {
          const result = this.roomManager.executeBotTurn(room.code);
          if (!result) return;
          const guess = result.publicState.latestGuess;
          if (guess) {
            this.io.to(result.room.code).emit('game:guessResult', guess);
            if (guess.cardsSwapped) {
              this.io.to(result.room.code).emit('game:cardSwap', {
                searcherPlayerId: guess.searcherPlayerId,
                guessedPlayerId: guess.guessedPlayerId,
                nextSearcherPlayerId: guess.nextSearcherPlayerId,
              });
            }
          }
          this.broadcastRoomState(result);
          this.scheduleBotStepIfNeeded(result.room);
        } catch (err) {
          console.warn(
            `[BotTurn] Error during bot guess in ${room.code}:`,
            err instanceof Error ? err.message : String(err),
          );
        }
      }, delayMs);
      handle.unref?.();
      this.botTurnTimers.set(room.code, handle);
      return;
    }

    if (rs.phase === 'guess_feedback' && rs.latestGuess) {
      const searcher = room.players.find(
        (p) => p.id === rs.latestGuess?.searcherPlayerId,
      );
      if (!searcher) return;
      const guessed = room.players.find(
        (p) => p.id === rs.latestGuess?.guessedPlayerId,
      );
      const involvesHuman =
        !searcher.isBot || Boolean(guessed && !guessed.isBot);

      const feedbackDelayMs = !rs.latestGuess.cardsSwapped
        ? 2200
        : involvesHuman
          ? 7500
          : 3500;

      const handle = setTimeout(() => {
        this.botTurnTimers.delete(room.code);
        try {
          const result = this.roomManager.autoContinueFeedback(room.code);
          if (!result) return;
          if (
            result.publicState.phase === 'round_result' &&
            result.publicState.latestRoundSummary
          ) {
            this.io
              .to(result.room.code)
              .emit('game:roundResult', result.publicState.latestRoundSummary);
          } else if (result.publicState.phase === 'rank_hunt') {
            this.io.to(result.room.code).emit('game:turnStarted', {
              searcherPlayerId: result.publicState.currentSearcherPlayerId,
              searcherRole: result.publicState.currentSearcherRole,
              targetRole: result.publicState.targetRole,
              timer: result.publicState.timer,
            });
          }
          this.broadcastRoomState(result);
          this.scheduleBotStepIfNeeded(result.room);
        } catch (err) {
          console.warn(
            `[BotTurn] Error during auto feedback continue in ${room.code}:`,
            err instanceof Error ? err.message : String(err),
          );
        }
      }, feedbackDelayMs);
      handle.unref?.();
      this.botTurnTimers.set(room.code, handle);
    }
  }

  private broadcastRoomState(result: RoomActionResult): void {
    this.io.to(result.room.code).emit('room:updated', result.publicState);
    this.io.to(result.room.code).emit('game:state', result.publicState);

    for (const [playerId, socketId] of result.room.activeSocketsByUserId.entries()) {
      const privateState = result.privateStates.get(playerId);
      if (privateState) {
        this.io.to(socketId).emit('game:privateState', privateState);
      }
    }
  }

  private disconnectReplacedSocket(socketId: string | null | undefined): void {
    if (!socketId) return;
    const oldSocket = this.io.sockets.sockets.get(socketId);
    if (oldSocket) {
      oldSocket.emit('room:error', {
        code: 'SESSION_REPLACED',
        message: 'Connected from another session.',
      });
      oldSocket.disconnect(true);
    }
  }

  private sendError(
    socket: Socket,
    eventName: 'room:error' | 'game:error',
    err: unknown,
    ack?: AckCallback,
  ): void {
    const code = err instanceof RoomError ? err.code : 'INTERNAL_ERROR';
    const message = err instanceof Error ? err.message : 'An unexpected error occurred.';
    socket.emit(eventName, { code, message });
    ack?.({ ok: false, code, error: message });
  }

  private buildSanitizedSharedCardsEnvelope(roomCode: string): {
    roomCode: string;
    contributors: string[];
    cards: SharedCustomCardEntry[];
  } {
    const perRoom = this.roomSharedCards.get(roomCode);
    const mergedByRole = new Map<string, SharedCustomCardEntry>();
    const contributors: string[] = [];
    if (perRoom) {
      for (const entry of perRoom.values()) {
        if (entry.cards.length > 0) {
          contributors.push(entry.displayName);
          for (const card of entry.cards) {
            mergedByRole.set(card.role, card);
          }
        }
      }
    }
    return {
      roomCode,
      contributors,
      cards: [...mergedByRole.values()],
    };
  }

  private emitRoomSharedCardsToSocket(roomCode: string, socket: Socket): void {
    const envelope = this.buildSanitizedSharedCardsEnvelope(roomCode);
    if (envelope.cards.length > 0) {
      socket.emit('room:customCardsUpdated', envelope);
    }
  }

  private broadcastRoomSharedCards(roomCode: string): void {
    const envelope = this.buildSanitizedSharedCardsEnvelope(roomCode);
    this.io.to(roomCode).emit('room:customCardsUpdated', envelope);
  }

  private removeSharedCardsForUser(
    roomCode: string,
    userId: string,
    roomClosed: boolean,
  ): void {
    if (roomClosed) {
      this.roomSharedCards.delete(roomCode);
      return;
    }
    const perRoom = this.roomSharedCards.get(roomCode);
    if (!perRoom) return;
    if (perRoom.delete(userId)) {
      this.broadcastRoomSharedCards(roomCode);
    }
  }

  async close(): Promise<void> {
    clearInterval(this.cleanupHandle);
    for (const timer of this.botTurnTimers.values()) {
      clearTimeout(timer);
    }
    this.botTurnTimers.clear();
    this.roomSharedCards.clear();
    this.roomManager.closeAllRooms();
    await new Promise<void>((resolve) => {
      this.io.close(() => resolve());
    });
  }
}
