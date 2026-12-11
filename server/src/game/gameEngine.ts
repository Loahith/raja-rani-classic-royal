import {
  AuthoritativeRoundState,
  PrivatePlayerState,
  PublicGameState,
  RoleType,
  RoomRecord,
} from '../models/types.js';
import { nextDealerIndex } from './dealerService.js';
import { buildMatchResult } from './matchManager.js';
import { assignRolesToPlayers } from './roleAssignment.js';
import { findPlayerWithRole, nextRoleAfter, resolveRankGuess } from './roleChain.js';
import { ROLE_LABELS } from './roleConfig.js';
import { sanitizeGuessOutcome, scoreRound } from './scoringService.js';

export class GameEngine {
  startMatch(room: RoomRecord): void {
    room.players = room.players.map((p) => ({ ...p, totalScore: 0 }));
    const assignments = assignRolesToPlayers(room.players);
    room.status = 'playing';
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    room.roundState = {
      roundNumber: 1,
      dealerIndex: 0,
      phase: 'role_reveal',
      assignments,
      confirmedPlayerIds: [],
      currentSearcherPlayerId: null,
      currentSearcherRole: null,
      targetRole: null,
      latestGuess: null,
      guessHistory: [],
      latestRoundSummary: null,
      roundHistory: [],
      lastWinnerMatchResult: null,
      timerStartedAt: null,
      timerDeadlineAt: null,
    };
  }

  beginRankHunt(room: RoomRecord, actingUserId: string): void {
    const rs = room.roundState;
    if (!rs || rs.phase !== 'role_reveal') {
      throw new Error('Round is not ready to start the hunt.');
    }
    if (actingUserId !== room.hostPlayerId) {
      throw new Error('Only the room host can begin the royal hunt.');
    }

    const kingId = findPlayerWithRole(rs.assignments, 'raja');
    if (!kingId) {
      throw new Error('Raja role missing.');
    }
    const firstTarget = nextRoleAfter(room.players.length, 'raja');
    if (!firstTarget) {
      throw new Error('Invalid rank chain.');
    }

    rs.phase = 'rank_hunt';
    rs.confirmedPlayerIds = [];
    rs.currentSearcherPlayerId = kingId;
    rs.currentSearcherRole = 'raja';
    rs.targetRole = firstTarget;
    rs.latestGuess = null;
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
  }

  submitGuess(room: RoomRecord, actingUserId: string, guessedPlayerId: string): void {
    const rs = room.roundState;
    if (!rs || rs.phase !== 'rank_hunt') {
      throw new Error('Guesses are only accepted during an active hunt.');
    }

    const resolution = resolveRankGuess({
      players: room.players,
      assignments: rs.assignments,
      confirmedPlayerIds: rs.confirmedPlayerIds,
      currentSearcherPlayerId: rs.currentSearcherPlayerId,
      currentSearcherRole: rs.currentSearcherRole,
      targetRole: rs.targetRole,
      actingUserId,
      guessedPlayerId,
    });

    rs.assignments = resolution.updatedAssignments;
    rs.confirmedPlayerIds = resolution.updatedConfirmedPlayerIds;
    rs.currentSearcherPlayerId = resolution.nextSearcherPlayerId;
    rs.currentSearcherRole = resolution.nextSearcherRole;
    rs.targetRole = resolution.nextTargetRole;
    rs.latestGuess = resolution.outcome;
    rs.guessHistory = [...rs.guessHistory, resolution.outcome];
    rs.phase = 'guess_feedback';

    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
  }

  continueAfterFeedback(room: RoomRecord, actingUserId: string): void {
    const rs = room.roundState;
    if (!rs || rs.phase !== 'guess_feedback') {
      throw new Error('No active guess verdict to continue from.');
    }
    if (
      actingUserId !== room.hostPlayerId &&
      actingUserId !== rs.latestGuess?.searcherPlayerId
    ) {
      throw new Error('Only the host or acting player can continue.');
    }

    if (rs.targetRole !== null) {
      rs.phase = 'rank_hunt';
      room.stateVersion += 1;
      room.lastActivityAt = Date.now();
      return;
    }

    const latest = rs.latestGuess;
    const thiefCaught = Boolean(latest && latest.targetRole === 'thief' && latest.isCorrect);
    this.finalizeRound(room, thiefCaught, false);
  }

  handleRoundTimeout(room: RoomRecord): boolean {
    const rs = room.roundState;
    if (!rs) return false;
    if (rs.phase !== 'rank_hunt' && rs.phase !== 'guess_feedback' && rs.phase !== 'role_reveal') {
      return false;
    }
    // Timer expired: Thief escapes!
    this.finalizeRound(room, false, true);
    return true;
  }

  private finalizeRound(room: RoomRecord, thiefCaught: boolean, timedOut: boolean): void {
    const rs = room.roundState;
    if (!rs) return;

    const scored = scoreRound({
      roundNumber: rs.roundNumber,
      players: room.players,
      finalAssignments: rs.assignments,
      guessHistory: rs.guessHistory,
      thiefCaught,
      timedOut,
      scoring: room.settings.scoring,
    });

    room.players = scored.updatedPlayers;
    rs.latestRoundSummary = scored.summary;
    rs.roundHistory = [...rs.roundHistory, scored.summary];
    rs.phase = 'round_result';
    rs.timerStartedAt = null;
    rs.timerDeadlineAt = null;
    room.status = 'round_finished';
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
  }

  startNextRound(room: RoomRecord, actingUserId: string): void {
    const rs = room.roundState;
    if (!rs || rs.phase !== 'round_result') {
      throw new Error('Current round must finish before starting the next round.');
    }
    if (actingUserId !== room.hostPlayerId) {
      throw new Error('Only the host can start the next round.');
    }
    if (rs.roundNumber >= room.settings.targetRounds) {
      throw new Error('All configured rounds have already been played.');
    }

    const nextRoundNum = rs.roundNumber + 1;
    const nextDealer = nextDealerIndex(rs.dealerIndex, room.players.length);
    const assignments = assignRolesToPlayers(room.players);

    room.status = 'playing';
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
    room.roundState = {
      roundNumber: nextRoundNum,
      dealerIndex: nextDealer,
      phase: 'role_reveal',
      assignments,
      confirmedPlayerIds: [],
      currentSearcherPlayerId: null,
      currentSearcherRole: null,
      targetRole: null,
      latestGuess: null,
      guessHistory: [],
      latestRoundSummary: null,
      roundHistory: rs.roundHistory,
      lastWinnerMatchResult: null,
      timerStartedAt: null,
      timerDeadlineAt: null,
    };
  }

  finishMatch(room: RoomRecord, actingUserId: string): void {
    const rs = room.roundState;
    if (!rs || rs.phase !== 'round_result') {
      throw new Error('Match can only conclude after a completed round.');
    }
    if (actingUserId !== room.hostPlayerId) {
      throw new Error('Only the host can finish the match.');
    }

    rs.lastWinnerMatchResult = buildMatchResult(room.players, rs);
    rs.phase = 'match_result';
    room.status = 'match_finished';
    room.stateVersion += 1;
    room.lastActivityAt = Date.now();
  }

  /**
   * Produces the sanitized public state snapshot.
   * CRITICAL: NEVER includes hidden/unrevealed `assignments` during `role_reveal`, `rank_hunt`, or `guess_feedback`.
   */
  serializePublicState(room: RoomRecord): PublicGameState {
    const rs: AuthoritativeRoundState | null = room.roundState;
    const confirmedRoles: Record<string, RoleType> = {};
    let kingPlayerId: string | null = null;

    if (rs) {
      kingPlayerId = findPlayerWithRole(rs.assignments, 'raja');
      for (const confirmedId of rs.confirmedPlayerIds) {
        const r = rs.assignments[confirmedId];
        if (r) {
          confirmedRoles[confirmedId] = r;
        }
      }
    }

    return {
      roomCode: room.code,
      roomStatus: room.status,
      phase: rs?.phase ?? 'lobby',
      stateVersion: room.stateVersion,
      hostPlayerId: room.hostPlayerId,
      settings: room.settings,
      players: room.players.map((p) => ({ ...p })),
      roundNumber: rs?.roundNumber ?? 0,
      targetRounds: room.settings.targetRounds,
      dealerIndex: rs?.dealerIndex ?? 0,
      kingPlayerId,
      confirmedPlayerIds: rs ? [...rs.confirmedPlayerIds] : [],
      confirmedRoles,
      currentSearcherPlayerId: rs?.currentSearcherPlayerId ?? null,
      currentSearcherRole: rs?.currentSearcherRole ?? null,
      targetRole: rs?.targetRole ?? null,
      latestGuess: rs?.latestGuess ? sanitizeGuessOutcome(rs.latestGuess) : null,
      latestRoundSummary: rs?.latestRoundSummary ?? null,
      matchResult: rs?.lastWinnerMatchResult ?? null,
      timer: {
        enabled: room.settings.turnTimerSeconds !== null,
        durationSeconds: room.settings.turnTimerSeconds,
        startedAt: rs?.timerStartedAt ?? null,
        deadlineAt: rs?.timerDeadlineAt ?? null,
        serverNow: Date.now(),
      },
    };
  }

  /**
   * Produces a player's strictly private state snapshot (only their own secret role).
   */
  serializePrivateState(room: RoomRecord, playerId: string): PrivatePlayerState {
    const rs = room.roundState;
    const myRole = rs ? (rs.assignments[playerId] ?? null) : null;
    const isMyTurn =
      Boolean(rs && rs.phase === 'rank_hunt' && rs.currentSearcherPlayerId === playerId);
    const mustFindRole = isMyTurn ? (rs?.targetRole ?? null) : null;

    let instruction: string | null = null;
    if (rs) {
      if (rs.phase === 'role_reveal' && myRole) {
        instruction = `Your secret role is ${ROLE_LABELS[myRole]}. Guard it carefully!`;
      } else if (isMyTurn && mustFindRole) {
        instruction = `Your turn! Find who holds ${ROLE_LABELS[mustFindRole]}.`;
      } else if (rs.phase === 'guess_feedback' && rs.latestGuess?.cardsSwapped) {
        if (
          rs.latestGuess.searcherPlayerId === playerId ||
          rs.latestGuess.guessedPlayerId === playerId
        ) {
          instruction = myRole
            ? `Cards swapped! Your new secret role is ${ROLE_LABELS[myRole]}.`
            : null;
        }
      }
    }

    return {
      roomCode: room.code,
      playerId,
      stateVersion: room.stateVersion,
      roundNumber: rs?.roundNumber ?? 0,
      myRole,
      isMyTurn,
      mustFindRole,
      instruction,
    };
  }
}
