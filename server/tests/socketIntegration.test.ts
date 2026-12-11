import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import test from 'node:test';
import { SignJWT } from 'jose';
import { io as ioc, Socket as ClientSocket } from 'socket.io-client';
import { createApp } from '../src/app.js';
import { ServerConfig } from '../src/config/env.js';
import { PrivatePlayerState, PublicGameState } from '../src/models/types.js';
import { createSupabaseJwtVerifier } from '../src/socket/authVerifier.js';
import { AckResponse, MultiplayerSocketServer } from '../src/socket/socketServer.js';

const TEST_SECRET = 'integration-test-jwt-secret-key-32-bytes';

function makeTestConfig(): ServerConfig {
  return {
    port: 0,
    nodeEnv: 'test',
    clientOrigins: '*',
    supabaseUrl: '',
    supabaseAnonKey: '',
    supabaseJwtSecret: TEST_SECRET,
    roomIdleTtlMs: 120_000,
    reconnectGraceMs: 60_000,
    cleanupIntervalMs: 60_000,
  };
}

async function signUserJwt(userId: string, name: string): Promise<string> {
  const key = new TextEncoder().encode(TEST_SECRET);
  return new SignJWT({
    sub: userId,
    email: `${userId}@royal.test`,
    role: 'authenticated',
    user_metadata: {
      username: userId,
      display_name: name,
      avatar_id: 'tom',
    },
  })
    .setProtectedHeader({ alg: 'HS256' })
    .setIssuedAt()
    .setExpirationTime('1h')
    .sign(key);
}

function connectClient(baseUrl: string, token: string): Promise<ClientSocket> {
  return new Promise((resolve, reject) => {
    const client = ioc(baseUrl, {
      auth: { token },
      transports: ['websocket'],
      forceNew: true,
      reconnection: false,
    });
    client.on('connect', () => resolve(client));
    client.on('connect_error', (err) => {
      client.close();
      reject(err);
    });
  });
}

function emitWithAck<T = AckResponse>(
  socket: ClientSocket,
  event: string,
  payload?: unknown,
): Promise<T> {
  return new Promise((resolve) => {
    socket.emit(event, payload ?? {}, (ack: T) => resolve(ack));
  });
}

test('Socket.IO multi-client match, privacy, reconnection, and completion', async () => {
  const config = makeTestConfig();
  const app = createApp(config);
  const httpServer = createServer(app);
  const socketServer = new MultiplayerSocketServer(
    httpServer,
    config,
    createSupabaseJwtVerifier(config),
  );

  await new Promise<void>((resolve) => httpServer.listen(0, '127.0.0.1', resolve));
  const address = httpServer.address();
  assert.ok(address && typeof address === 'object');
  const baseUrl = `http://127.0.0.1:${address.port}`;

  const clients: ClientSocket[] = [];

  try {
    // 1. Unauthenticated / invalid token connection is rejected
    await assert.rejects(() => connectClient(baseUrl, 'invalid-jwt'));

    // 2. Connect 4 authenticated players
    const latestPublic = new Map<string, PublicGameState>();
    const latestPrivate = new Map<string, PrivatePlayerState>();

    for (let i = 1; i <= 4; i += 1) {
      const uid = `player_${i}`;
      const token = await signUserJwt(uid, `Noble ${i}`);
      const sock = await connectClient(baseUrl, token);
      sock.on('game:state', (state: PublicGameState) => {
        latestPublic.set(uid, state);
      });
      sock.on('game:privateState', (priv: PrivatePlayerState) => {
        latestPrivate.set(uid, priv);
      });
      clients.push(sock);
    }

    // 3. Player 1 creates private room
    const createAck = await emitWithAck(clients[0], 'room:create', {
      settings: { targetRounds: 1, turnTimerSeconds: null },
    });
    assert.equal(createAck.ok, true);
    const roomCode = createAck.roomCode!;
    assert.equal(roomCode.length, 6);

    // 4. Players 2-4 join room
    for (let i = 1; i < 4; i += 1) {
      const joinAck = await emitWithAck(clients[i], 'room:join', { roomCode });
      assert.equal(joinAck.ok, true);
    }

    // Wait briefly for room:updated events
    await new Promise((r) => setTimeout(r, 80));
    assert.equal(latestPublic.get('player_1')?.players.length, 4);

    // 5. All mark ready and host starts match
    for (let i = 1; i < 4; i += 1) {
      const readyAck = await emitWithAck(clients[i], 'room:ready');
      assert.equal(readyAck.ok, true);
    }

    const startAck = await emitWithAck(clients[0], 'room:startGame');
    assert.equal(startAck.ok, true);
    await new Promise((r) => setTimeout(r, 80));

    // 6. Privacy check: every player has their own distinct myRole & public state has no assignments map
    const assignedRoles = new Set<string>();
    for (let i = 1; i <= 4; i += 1) {
      const priv = latestPrivate.get(`player_${i}`);
      const pub = latestPublic.get(`player_${i}`);
      assert.ok(priv?.myRole);
      assert.equal(priv.playerId, `player_${i}`);
      assert.equal('assignments' in (pub ?? {}), false);
      assignedRoles.add(priv.myRole);
    }
    assert.equal(assignedRoles.size, 4);

    // 7. Begin hunt -> disconnect player_2 -> reconnect with fresh socket -> restore state & private role
    const beginAck = await emitWithAck(clients[0], 'game:beginHunt');
    assert.equal(beginAck.ok, true);
    await new Promise((r) => setTimeout(r, 60));

    const p2RoleBeforeDisconnect = latestPrivate.get('player_2')?.myRole;
    clients[1].close();
    await new Promise((r) => setTimeout(r, 80));

    const p2AfterDrop = latestPublic.get('player_1')?.players.find((p) => p.id === 'player_2');
    assert.equal(p2AfterDrop?.isConnected, false);

    // Reconnect Player 2 on a brand new socket
    const p2Token = await signUserJwt('player_2', 'Noble 2');
    const reconnectedP2 = await connectClient(baseUrl, p2Token);
    reconnectedP2.on('game:state', (state: PublicGameState) => {
      latestPublic.set('player_2', state);
    });
    reconnectedP2.on('game:privateState', (priv: PrivatePlayerState) => {
      latestPrivate.set('player_2', priv);
    });
    clients[1] = reconnectedP2;

    const reconAck = await emitWithAck(reconnectedP2, 'player:reconnect', { roomCode });
    assert.equal(reconAck.ok, true);
    assert.equal(reconAck.privateState?.myRole, p2RoleBeforeDisconnect);
    assert.equal(reconAck.publicState?.phase, 'rank_hunt');

    // 8. Complete entire round over sockets using private role state to drive turns
    let safety = 0;
    while (latestPublic.get('player_1')?.phase === 'rank_hunt' && safety < 15) {
      safety += 1;
      const pub = latestPublic.get('player_1')!;
      const searcherId = pub.currentSearcherPlayerId!;
      const targetRole = pub.targetRole!;
      const searcherIdx = Number(searcherId.split('_')[1]) - 1;

      const targetId = ['player_1', 'player_2', 'player_3', 'player_4'].find(
        (uid) => latestPrivate.get(uid)?.myRole === targetRole,
      )!;

      const guessAck = await emitWithAck(clients[searcherIdx], 'game:submitGuess', {
        guessedPlayerId: targetId,
        stateVersion: pub.stateVersion,
      });
      assert.equal(guessAck.ok, true);

      const contAck = await emitWithAck(clients[0], 'game:continue');
      assert.equal(contAck.ok, true);
      await new Promise((r) => setTimeout(r, 40));
    }

    assert.equal(latestPublic.get('player_1')?.phase, 'round_result');
    assert.equal(latestPublic.get('player_4')?.latestRoundSummary?.thiefCaught, true);

    const finishAck = await emitWithAck(clients[0], 'game:finishMatch');
    assert.equal(finishAck.ok, true);
    assert.equal(finishAck.publicState?.phase, 'match_result');
    assert.equal(finishAck.publicState?.matchResult?.rankings[0].totalScore, 1000);
  } finally {
    for (const c of clients) {
      c.close();
    }
    await socketServer.close();
    await new Promise<void>((resolve) => httpServer.close(() => resolve()));
  }
});

test('Socket.IO private room supports 1 human + 3 filler bots through full match without leaking bot roles', async () => {
  const config = makeTestConfig();
  const app = createApp(config);
  const httpServer = createServer(app);
  const socketServer = new MultiplayerSocketServer(
    httpServer,
    config,
    createSupabaseJwtVerifier(config),
  );

  await new Promise<void>((resolve) => httpServer.listen(0, '127.0.0.1', resolve));
  const address = httpServer.address();
  assert.ok(address && typeof address === 'object');
  const baseUrl = `http://127.0.0.1:${address.port}`;

  const token = await signUserJwt('solo_host', 'Solo Host');
  const hostSocket = await connectClient(baseUrl, token);

  let latestPublic: PublicGameState | undefined;
  let latestPrivate: PrivatePlayerState | undefined;

  hostSocket.on('game:state', (state: PublicGameState) => {
    latestPublic = state;
  });
  hostSocket.on('game:privateState', (priv: PrivatePlayerState) => {
    latestPrivate = priv;
  });

  try {
    const createAck = await emitWithAck(hostSocket, 'room:create', {
      settings: { targetRounds: 1 },
    });
    assert.equal(createAck.ok, true);

    const fillAck = await emitWithAck(hostSocket, 'room:fillBots', {
      targetCount: 4,
    });
    assert.equal(fillAck.ok, true);
    assert.equal(fillAck.publicState?.players.length, 4);
    assert.equal(fillAck.publicState?.players.filter((p) => p.isBot).length, 3);
    assert.equal(fillAck.publicState?.players.every((p) => p.isReady), true);

    const startAck = await emitWithAck(hostSocket, 'room:startGame');
    assert.equal(startAck.ok, true);
    const beginAck = await emitWithAck(hostSocket, 'game:beginHunt');
    assert.equal(beginAck.ok, true);

    // Wait and drive human turns while bots automatically resolve their own turns + feedback
    const deadline = Date.now() + 45_000;
    while (Date.now() < deadline && latestPublic?.phase !== 'round_result') {
      const pub = latestPublic;
      if (pub?.phase === 'rank_hunt' && pub.currentSearcherPlayerId === 'solo_host') {
        const candidate = pub.players.find(
          (p) => p.id !== 'solo_host' && !pub.confirmedPlayerIds.includes(p.id),
        )!;
        await emitWithAck(hostSocket, 'game:submitGuess', {
          guessedPlayerId: candidate.id,
          stateVersion: pub.stateVersion,
        });
      } else if (pub?.phase === 'guess_feedback' && pub.latestGuess?.searcherPlayerId === 'solo_host') {
        await emitWithAck(hostSocket, 'game:continue');
      }
      await new Promise((r) => setTimeout(r, 80));
    }

    assert.equal(latestPublic?.phase, 'round_result');
    assert.ok(latestPublic?.latestRoundSummary);
    assert.ok(latestPrivate?.myRole);
    // Privacy: public state never carries secret assignments map
    assert.equal('assignments' in (latestPublic as unknown as Record<string, unknown>), false);

    const finishAck = await emitWithAck(hostSocket, 'game:finishMatch');
    assert.equal(finishAck.ok, true);
    assert.equal(finishAck.publicState?.phase, 'match_result');
  } finally {
    hostSocket.close();
    await socketServer.close();
    await new Promise<void>((resolve) => httpServer.close(() => resolve()));
  }
});
