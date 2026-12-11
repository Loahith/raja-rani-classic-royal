import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import { io as ClientIO, Socket as ClientSocket } from 'socket.io-client';
import { ServerConfig } from '../src/config/env.js';
import { RoomManager } from '../src/rooms/roomManager.js';
import { MultiplayerSocketServer } from '../src/socket/socketServer.js';
import { AuthenticatedUser } from '../src/models/types.js';
import { validateSharedCardsPayload } from '../src/game/customCardValidator.js';

const VALID_TINY_PNG_B64 = Buffer.from([
  0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
  0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
]).toString('base64');

function emitWithAck(
  socket: ClientSocket,
  event: string,
  payload: unknown = {},
): Promise<{ ok: boolean; error?: string; code?: string; roomCode?: string }> {
  return new Promise((resolve) => {
    socket.emit(event, payload, (res: { ok: boolean; error?: string; code?: string; roomCode?: string }) =>
      resolve(res),
    );
  });
}

test('Custom card validator rejects bad formats, oversized payloads, and path fields', () => {
  assert.throws(() => validateSharedCardsPayload('bad'));
  assert.throws(() =>
    validateSharedCardsPayload([
      {
        role: 'raja',
        mimeType: 'image/png',
        dataBase64: VALID_TINY_PNG_B64,
        storageKey: '../etc/passwd',
      },
    ]),
  );
  assert.throws(() =>
    validateSharedCardsPayload([
      {
        role: 'raja',
        mimeType: 'image/svg+xml',
        dataBase64: Buffer.from('<svg></svg>').toString('base64'),
      },
    ]),
  );
  assert.throws(() =>
    validateSharedCardsPayload([
      {
        role: 'raja',
        mimeType: 'image/png',
        dataBase64: Buffer.alloc(260 * 1024, 1).toString('base64'),
      },
    ]),
  );

  const valid = validateSharedCardsPayload([
    {
      role: 'raja',
      mimeType: 'image/png',
      dataBase64: VALID_TINY_PNG_B64,
    },
  ]);
  assert.equal(valid.length, 1);
  assert.equal(valid[0].role, 'raja');
});

test('Socket.IO room custom card sharing requires auth/room membership, isolates snapshots, and clears on leave', async () => {
  const httpServer = http.createServer();
  const roomManager = new RoomManager();
  const config: ServerConfig = {
    port: 0,
    nodeEnv: 'test',
    clientOrigins: '*',
    supabaseUrl: '',
    supabaseJwtSecret: 'test-secret',
    supabaseAnonKey: '',
    roomIdleTtlMs: 600_000,
    reconnectGraceMs: 60_000,
    cleanupIntervalMs: 60_000,
  };

  const users = new Map<string, AuthenticatedUser>([
    ['tok_a', { userId: 'u_a', username: 'host_a', displayName: 'Host A', avatarId: 'raja', isGuest: false }],
    ['tok_b', { userId: 'u_b', username: 'guest_b', displayName: 'Guest B', avatarId: 'rani', isGuest: false }],
    ['tok_outsider', { userId: 'u_out', username: 'out', displayName: 'Outsider', avatarId: 'thief', isGuest: false }],
  ]);

  const socketServer = new MultiplayerSocketServer(
    httpServer,
    config,
    async (token) => {
      const u = users.get(token);
      if (!u) throw new Error('Unauthorized');
      return u;
    },
    roomManager,
  );

  await new Promise<void>((resolve) => httpServer.listen(0, resolve));
  const address = httpServer.address() as { port: number };
  const baseUrl = `http://localhost:${address.port}`;

  const connectUser = (tok: string): Promise<ClientSocket> =>
    new Promise((resolve, reject) => {
      const s = ClientIO(baseUrl, { auth: { token: tok }, transports: ['websocket'] });
      s.on('connect', () => resolve(s));
      s.on('connect_error', reject);
    });

  const sockA = await connectUser('tok_a');
  const sockB = await connectUser('tok_b');
  const sockOutsider = await connectUser('tok_outsider');

  let bCardsEvents = 0;
  let bLatestCards: Array<{ role: string; dataBase64: string }> = [];
  let outsiderGotEvent = false;
  let lastPublicJson = '';

  sockB.on('room:customCardsUpdated', (data: { cards?: Array<{ role: string; dataBase64: string }> }) => {
    bCardsEvents++;
    bLatestCards = data.cards ?? [];
  });
  sockB.on('room:updated', (pub: unknown) => {
    lastPublicJson = JSON.stringify(pub);
  });
  sockOutsider.on('room:customCardsUpdated', () => {
    outsiderGotEvent = true;
  });

  try {
    const createRes = await emitWithAck(sockA, 'room:create');
    assert.equal(createRes.ok, true);
    const roomCode = createRes.roomCode!;

    const joinRes = await emitWithAck(sockB, 'room:join', { roomCode });
    assert.equal(joinRes.ok, true);

    // Outsider cannot share into rooms they are not in
    const outsiderRes = await emitWithAck(sockOutsider, 'room:shareCustomCards', {
      consent: true,
      cards: [{ role: 'raja', mimeType: 'image/png', dataBase64: VALID_TINY_PNG_B64 }],
    });
    assert.equal(outsiderRes.ok, false);
    assert.equal(outsiderRes.code, 'NOT_IN_ROOM');

    // Host A consents and shares Raja card -> Guest B receives it, Outsider does NOT, public snapshot has NO image data
    const shareRes = await emitWithAck(sockA, 'room:shareCustomCards', {
      consent: true,
      cards: [{ role: 'raja', mimeType: 'image/png', dataBase64: VALID_TINY_PNG_B64 }],
    });
    assert.equal(shareRes.ok, true);

    await new Promise((r) => setTimeout(r, 120));
    assert.equal(bCardsEvents >= 1, true);
    assert.equal(bLatestCards.length, 1);
    assert.equal(bLatestCards[0].role, 'raja');
    assert.equal(outsiderGotEvent, false);
    assert.equal(lastPublicJson.includes(VALID_TINY_PNG_B64), false);

    // Revoking consent clears shared cards
    const revokeRes = await emitWithAck(sockA, 'room:shareCustomCards', { consent: false });
    assert.equal(revokeRes.ok, true);
    await new Promise((r) => setTimeout(r, 100));
    assert.equal(bLatestCards.length, 0);
  } finally {
    sockA.close();
    sockB.close();
    sockOutsider.close();
    await socketServer.close();
    await new Promise<void>((resolve) => httpServer.close(() => resolve()));
  }
});
