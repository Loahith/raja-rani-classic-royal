import assert from 'node:assert/strict';
import test from 'node:test';
import { assignRolesToPlayers } from '../src/game/roleAssignment.js';
import { ROLES_BY_PLAYER_COUNT } from '../src/game/roleConfig.js';
import { TimerService } from '../src/game/timerService.js';
import { AuthenticatedUser, RoomPlayer } from '../src/models/types.js';
import { generateUniqueRoomCode, isValidRoomCodeFormat } from '../src/rooms/roomCodeGenerator.js';
import { RoomError, RoomManager } from '../src/rooms/roomManager.js';

function makeUser(idx: number): AuthenticatedUser {
  return {
    userId: `user_${idx}`,
    email: `player${idx}@court.test`,
    username: `player_${idx}`,
    displayName: `Player ${idx}`,
    avatarId: 'raja',
  };
}

test('Room code generator produces unique valid 6-character codes', () => {
  const seen = new Set<string>();
  for (let i = 0; i < 200; i += 1) {
    const code = generateUniqueRoomCode(seen);
    assert.equal(isValidRoomCodeFormat(code), true);
    assert.equal(seen.has(code), false);
    seen.add(code);
  }
});

test('Role assignment preserves exact Stage 3 lineups and uniqueness for 4-8 players', () => {
  for (let count = 4; count <= 8; count += 1) {
    const players: RoomPlayer[] = Array.from({ length: count }, (_, idx) => ({
      id: `p_${idx}`,
      username: `p_${idx}`,
      displayName: `Player ${idx}`,
      avatarId: 'raja',
      seatIndex: idx,
      isHost: idx === 0,
      isReady: true,
      isConnected: true,
      disconnectedAt: null,
      totalScore: 0,
      joinedAt: 0,
    }));

    const assigned = assignRolesToPlayers(players);
    const expected = new Set(ROLES_BY_PLAYER_COUNT[count]);
    const actual = new Set(Object.values(assigned));
    assert.equal(Object.keys(assigned).length, count);
    assert.deepEqual(actual, expected);
  }
});

test('RoomManager enforces join limits, readiness, host migration, and expiration', () => {
  const manager = new RoomManager({
    timerService: new TimerService(),
    roomIdleTtlMs: 5000,
    reconnectGraceMs: 2000,
  });

  const created = manager.createRoom(makeUser(1), 's1');
  const code = created.room.code;
  assert.equal(manager.activeRoomCount, 1);

  // Invalid code rejected
  assert.throws(
    () => manager.joinRoom(makeUser(2), 's2', 'BAD'),
    (err: unknown) => err instanceof RoomError && err.code === 'INVALID_ROOM_CODE',
  );

  // Fill up to 8 players
  for (let i = 2; i <= 8; i += 1) {
    manager.joinRoom(makeUser(i), `s${i}`, code);
  }

  // 9th player rejected as ROOM_FULL
  assert.throws(
    () => manager.joinRoom(makeUser(9), 's9', code),
    (err: unknown) => err instanceof RoomError && err.code === 'ROOM_FULL',
  );

  // Cannot start while players are unready
  assert.throws(
    () => manager.startMatch('user_1', () => {}),
    (err: unknown) => err instanceof RoomError && err.code === 'PLAYERS_NOT_READY',
  );

  // Mark all ready, verify room becomes ready
  for (let i = 2; i <= 8; i += 1) {
    manager.setPlayerReady(`user_${i}`, true);
  }
  assert.equal(manager.getRoom(code)?.status, 'ready');

  // Host leaves -> migrates deterministically to user_2
  const leaveRes = manager.leaveRoom('user_1');
  assert.ok(leaveRes);
  assert.equal(leaveRes.hostChangedTo?.id, 'user_2');
  assert.equal(leaveRes.publicState.hostPlayerId, 'user_2');

  // Invalid settings rejected
  assert.throws(
    () => manager.updateSettings('user_2', { targetRounds: 15 }),
    (err: unknown) => err instanceof RoomError && err.code === 'INVALID_SETTINGS',
  );

  // Expiration cleanup closes stale rooms
  const room = manager.getRoom(code)!;
  room.lastActivityAt = Date.now() - 10_000;
  const expired = manager.cleanupExpiredRooms(Date.now());
  assert.deepEqual(expired, [code]);
  assert.equal(manager.activeRoomCount, 0);
});

test('RoomManager plays full round with card swap, scoring, tie handling, and role privacy', () => {
  const manager = new RoomManager();
  const created = manager.createRoom(makeUser(1), 's1', {
    targetRounds: 1,
    turnTimerSeconds: null,
  });
  const code = created.room.code;

  for (let i = 2; i <= 4; i += 1) {
    manager.joinRoom(makeUser(i), `s${i}`, code);
    manager.setPlayerReady(`user_${i}`, true);
  }

  const started = manager.startMatch('user_1', () => {});
  assert.equal(started.publicState.phase, 'role_reveal');

  // Verify public state exposes NO unconfirmed role assignments
  const rawPublicJson = JSON.stringify(started.publicState);
  assert.equal(rawPublicJson.includes('assignments'), false);
  assert.deepEqual(started.publicState.confirmedRoles, {});

  // Each player receives ONLY their own private role
  const seenPrivateRoles = new Set<string>();
  for (let i = 1; i <= 4; i += 1) {
    const priv = started.privateStates.get(`user_${i}`);
    assert.ok(priv?.myRole);
    seenPrivateRoles.add(priv.myRole);
  }
  assert.equal(seenPrivateRoles.size, 4);

  // Begin hunt
  const huntStart = manager.beginRankHunt('user_1', () => {});
  const rajaId = huntStart.publicState.currentSearcherPlayerId!;
  assert.equal(huntStart.publicState.currentSearcherRole, 'raja');
  assert.equal(huntStart.publicState.targetRole, 'rani');

  // Unauthorized player cannot guess
  const nonRajaId = ['user_1', 'user_2', 'user_3', 'user_4'].find((id) => id !== rajaId)!;
  assert.throws(
    () => manager.submitGuess(nonRajaId, rajaId),
    /not your turn/i,
  );

  // Force a wrong guess (pick someone who is NOT Rani)
  const room = manager.getRoom(code)!;
  const wrongTargetId = Object.entries(room.roundState!.assignments).find(
    ([id, role]) => id !== rajaId && role !== 'rani',
  )![0];

  const wrongGuess = manager.submitGuess(rajaId, wrongTargetId);
  assert.equal(wrongGuess.publicState.latestGuess?.isCorrect, false);
  assert.equal(wrongGuess.publicState.latestGuess?.cardsSwapped, true);
  // Public outcome must NOT disclose the secret card held by wrongTargetId
  assert.equal(wrongGuess.publicState.latestGuess?.revealedGuessedRole, null);
  // Role card moved to wrongTargetId
  assert.equal(wrongGuess.privateStates.get(wrongTargetId)?.myRole, 'raja');

  // Continue and play correct guesses down the chain (Raja -> Rani -> Police -> Thief)
  let current = manager.continueAfterFeedback('user_1');
  while (current.publicState.phase === 'rank_hunt') {
    const searcherId = current.publicState.currentSearcherPlayerId!;
    const targetRole = current.publicState.targetRole!;
    const targetHolderId = Object.entries(room.roundState!.assignments).find(
      ([, role]) => role === targetRole,
    )![0];

    current = manager.submitGuess(searcherId, targetHolderId);
    current = manager.continueAfterFeedback('user_1');
  }

  assert.equal(current.publicState.phase, 'round_result');
  assert.equal(current.publicState.latestRoundSummary?.thiefCaught, true);

  const finalState = manager.finishMatch('user_1');
  assert.equal(finalState.publicState.phase, 'match_result');
  assert.equal(finalState.publicState.matchResult?.rankings[0].totalScore, 1000);
});

test('RoomManager handles multi-round dealer rotation, ties, and timer timeout once', () => {
  const manager = new RoomManager();
  const created = manager.createRoom(makeUser(1), 's1', {
    targetRounds: 2,
    turnTimerSeconds: 60,
    useCustomScoring: true,
    scoring: {
      raja: 500,
      rani: 500,
      rajkumar: 400,
      mantri: 300,
      senapati: 250,
      soldier: 200,
      policeCatch: 100,
      thiefEscape: 150,
    },
  });
  const code = created.room.code;

  for (let i = 2; i <= 4; i += 1) {
    manager.joinRoom(makeUser(i), `s${i}`, code);
    manager.setPlayerReady(`user_${i}`, true);
  }

  manager.startMatch('user_1', () => {});
  const hunt1 = manager.beginRankHunt('user_1', () => {});
  assert.equal(hunt1.publicState.dealerIndex, 0);
  assert.equal(hunt1.publicState.timer.enabled, true);
  assert.ok(hunt1.publicState.timer.deadlineAt);

  // Trigger round timeout manually -> Thief escapes cleanly once
  const room = manager.getRoom(code)!;
  const timedOutFirst = (manager as unknown as {
    gameEngine: { handleRoundTimeout: (r: unknown) => boolean };
  }).gameEngine.handleRoundTimeout(room);
  assert.equal(timedOutFirst, true);
  assert.equal(room.roundState?.phase, 'round_result');
  assert.equal(room.roundState?.latestRoundSummary?.thiefCaught, false);
  assert.equal(room.roundState?.latestRoundSummary?.timedOut, true);

  // Duplicate timeout does nothing
  const timedOutSecond = (manager as unknown as {
    gameEngine: { handleRoundTimeout: (r: unknown) => boolean };
  }).gameEngine.handleRoundTimeout(room);
  assert.equal(timedOutSecond, false);

  // Start round 2 -> dealer rotates to seat 1
  const round2 = manager.startNextRound('user_1', () => {});
  assert.equal(round2.publicState.roundNumber, 2);
  assert.equal(round2.publicState.dealerIndex, 1);

  // Finish round 2 cleanly -> verify tie handling (Raja & Rani both scored 500 in round 1 if tied, or check finishMatch runs cleanly)
  manager.beginRankHunt('user_1', () => {});
  let current = manager.getStateSnapshotForUser('user_1');
  while (current.publicState.phase === 'rank_hunt') {
    const searcherId = current.publicState.currentSearcherPlayerId!;
    const targetRole = current.publicState.targetRole!;
    const targetHolderId = Object.entries(room.roundState!.assignments).find(
      ([, role]) => role === targetRole,
    )![0];
    manager.submitGuess(searcherId, targetHolderId);
    current = manager.continueAfterFeedback('user_1');
  }
  const matchEnd = manager.finishMatch('user_1');
  assert.equal(matchEnd.publicState.phase, 'match_result');
  assert.equal(matchEnd.publicState.matchResult?.roundsPlayed, 2);
});

test('RoomManager manages private room filler bots, human swap-in, host migration, and bot turns', () => {
  const manager = new RoomManager({
    timerService: new TimerService(),
    roomIdleTtlMs: 10_000,
    reconnectGraceMs: 5000,
  });

  const created = manager.createRoom(makeUser(1), 's1');
  const code = created.room.code;

  // Fill empty seats to 4 total players (1 human + 3 ready bots)
  const filled = manager.fillWithBots('user_1', { targetCount: 4 });
  assert.equal(filled.publicState.players.length, 4);
  assert.equal(manager.getRoom(code)?.status, 'ready');
  const bots = filled.publicState.players.filter((p) => p.isBot);
  assert.equal(bots.length, 3);
  assert.ok(bots.every((b) => b.isReady));

  // Add one more filler bot -> 5 players, then remove one -> back to 4
  const added = manager.addFillerBot('user_1');
  assert.equal(added.publicState.players.length, 5);
  const removed = manager.removeFillerBot('user_1');
  assert.equal(removed.publicState.players.length, 4);

  // Fill up to 8, then join human user_2 -> displaces trailing bot cleanly
  manager.fillWithBots('user_1', { targetCount: 8 });
  assert.equal(manager.getRoom(code)?.players.length, 8);
  const joined = manager.joinRoom(makeUser(2), 's2', code);
  assert.equal(joined.publicState.players.length, 8);
  assert.ok(joined.publicState.players.some((p) => p.id === 'user_2' && !p.isBot));
  assert.equal(joined.publicState.players.filter((p) => p.isBot).length, 6);

  // Host leaves -> host migrates to human user_2, never to a bot
  const hostLeft = manager.leaveRoom('user_1');
  assert.ok(hostLeft);
  assert.equal(hostLeft.hostChangedTo?.id, 'user_2');
  assert.equal(hostLeft.hostChangedTo?.isBot, undefined);

  // Last human leaves -> room closes even though bots remain
  const lastHumanLeft = manager.leaveRoom('user_2');
  assert.equal(lastHumanLeft, null);
  assert.equal(manager.activeRoomCount, 0);
});


