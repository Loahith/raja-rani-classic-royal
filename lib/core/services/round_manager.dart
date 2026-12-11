import '../models/game_state.dart';
import '../models/player.dart';
import '../models/role.dart';
import '../models/round_models.dart';
import 'chit_selection_service.dart';
import 'dealer_turn_service.dart';
import 'rank_chain_service.dart';
import 'role_assignment_service.dart';
import 'scoring_service.dart';

/// Orchestrates round setup, chit selection, rank-chain hunt with card swaps, and scoring.
class RoundManager {
  RoundManager({
    RoleAssignmentService? roleAssignmentService,
    ChitSelectionService? chitSelectionService,
    DealerAndTurnService? dealerAndTurnService,
    RankChainService? rankChainService,
    ScoringService? scoringService,
  })  : _roleAssignmentService = roleAssignmentService ?? RoleAssignmentService(),
        _chitSelectionService =
            chitSelectionService ?? const ChitSelectionService(),
        _dealerAndTurnService =
            dealerAndTurnService ?? const DealerAndTurnService(),
        _rankChainService = rankChainService ?? const RankChainService(),
        _scoringService = scoringService ?? const ScoringService();

  final RoleAssignmentService _roleAssignmentService;
  final ChitSelectionService _chitSelectionService;
  final DealerAndTurnService _dealerAndTurnService;
  final RankChainService _rankChainService;
  final ScoringService _scoringService;

  /// Starts a fresh match at Round 1 with all scores reset to zero.
  GameState startMatch(
    List<Player> players, {
    int targetRounds = 1,
    int? turnTimerSeconds,
  }) {
    final resetPlayers = players
        .map((player) => player.copyWith(totalScore: 0))
        .toList(growable: false);
    final roles = _roleAssignmentService.createShuffledRoles(resetPlayers.length);
    final chits = _chitSelectionService.createChits(roles);

    return GameState(
      players: List<Player>.unmodifiable(resetPlayers),
      roundNumber: 1,
      targetRounds: targetRounds > 0 ? targetRounds : 1,
      turnTimerSeconds:
          (turnTimerSeconds != null && turnTimerSeconds > 0)
              ? turnTimerSeconds
              : null,
      dealerIndex: 0,
      phase: GamePhase.chitSelection,
      chits: chits,
      currentPickerIndex: 0,
      chitTurnStage: ChitTurnStage.awaitingPrivacyHandoff,
      assignments: const {},
      confirmedPlayerIds: const {},
      guessHistory: const [],
      roundHistory: const [],
    );
  }

  /// Starts the next round using the same players while preserving cumulative scores.
  GameState startNextRound(GameState state) {
    if (state.players.isEmpty) {
      throw StateError('Cannot start next round without players.');
    }
    final roles = _roleAssignmentService.createShuffledRoles(state.players.length);
    final chits = _chitSelectionService.createChits(roles);
    final nextDealer = _dealerAndTurnService.nextDealerIndex(
      state.dealerIndex,
      state.players.length,
    );

    return state.copyWith(
      roundNumber: state.roundNumber + 1,
      dealerIndex: nextDealer,
      phase: GamePhase.chitSelection,
      chits: chits,
      currentPickerIndex: 0,
      chitTurnStage: ChitTurnStage.awaitingPrivacyHandoff,
      assignments: const {},
      confirmedPlayerIds: const {},
      clearCurrentSearcher: true,
      clearTargetRole: true,
      clearLatestGuess: true,
      guessHistory: const [],
      clearLatestRoundSummary: true,
    );
  }

  GameState beginChitPicking(GameState state) =>
      _chitSelectionService.beginPickingForCurrentPlayer(state);

  GameState pickChit(GameState state, int chitIndex) =>
      _chitSelectionService.pickChit(state, chitIndex);

  GameState revealCurrentChit(GameState state) =>
      _chitSelectionService.revealPickedChit(state);

  GameState confirmCurrentChit(GameState state) =>
      _chitSelectionService.confirmAndHideChit(state);

  /// Moves from the King (Raja) public reveal banner into the rank-chain hunt.
  GameState beginRankHunt(GameState state) {
    if (state.phase != GamePhase.kingReveal) {
      throw StateError(
        'Cannot begin rank hunt from phase ${state.phase}.',
      );
    }
    final king = state.kingPlayer;
    if (king == null) {
      throw StateError('Raja (King) has not been assigned.');
    }
    final firstTarget =
        _rankChainService.nextRoleAfter(state.players.length, RoleType.raja);
    return state.copyWith(
      phase: GamePhase.rankHunt,
      confirmedPlayerIds: const {},
      currentSearcherPlayerId: king.id,
      currentSearcherRole: RoleType.raja,
      targetRole: firstTarget,
      clearLatestGuess: true,
    );
  }

  /// Evaluates the active searcher's guess, swapping cards if wrong.
  GameState submitGuess(GameState state, String guessedPlayerId) {
    final resolution = _rankChainService.resolveGuess(
      state: state,
      guessedPlayerId: guessedPlayerId,
    );

    final updatedHistory = [...state.guessHistory, resolution.outcome];

    return state.copyWith(
      phase: GamePhase.guessFeedback,
      assignments: resolution.updatedAssignments,
      confirmedPlayerIds: resolution.updatedConfirmedPlayerIds,
      currentSearcherPlayerId: resolution.nextSearcherPlayerId,
      clearCurrentSearcher: resolution.nextSearcherPlayerId == null,
      currentSearcherRole: resolution.nextSearcherRole,
      targetRole: resolution.nextTargetRole,
      clearTargetRole: resolution.nextTargetRole == null,
      latestGuess: resolution.outcome,
      guessHistory: List<GuessOutcome>.unmodifiable(updatedHistory),
    );
  }

  /// Advances after guess feedback to either the next hunt step or round scoring.
  GameState continueAfterFeedback(GameState state) {
    if (state.phase != GamePhase.guessFeedback) {
      throw StateError(
        'Cannot continue after feedback from phase ${state.phase}.',
      );
    }
    if (state.targetRole != null) {
      return state.copyWith(phase: GamePhase.rankHunt);
    }

    final latest = state.latestGuess;
    final thiefCaught = latest != null &&
        latest.targetRole == RoleType.thief &&
        latest.isCorrect;

    final scored = _scoringService.scoreRound(
      roundNumber: state.roundNumber,
      players: state.players,
      finalAssignments: state.assignments,
      guessHistory: state.guessHistory,
      thiefCaught: thiefCaught,
    );

    final updatedRoundHistory = [...state.roundHistory, scored.summary];
    return state.copyWith(
      players: scored.updatedPlayers,
      latestRoundSummary: scored.summary,
      roundHistory: List<RoundSummary>.unmodifiable(updatedRoundHistory),
      phase: GamePhase.roundResult,
    );
  }

  /// Ends the match and transitions to the final result screen.
  GameState finishMatch(GameState state) {
    if (state.phase != GamePhase.roundResult) {
      throw StateError('Can only finish match after a scored round.');
    }
    return state.copyWith(phase: GamePhase.matchResult);
  }

  /// Resets to setup phase when returning home.
  GameState resetToSetup() => const GameState();
}
