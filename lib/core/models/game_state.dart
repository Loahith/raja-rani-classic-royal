import 'chit.dart';
import 'player.dart';
import 'role.dart';
import 'round_models.dart';

/// Lifecycle phases for a single Raja Rani match & round.
enum GamePhase {
  setup,
  chitSelection,
  kingReveal,
  rankHunt,
  guessFeedback,
  roundResult,
  matchResult,
}

/// Sub-step within the secret chit selection phase to enforce privacy handoffs.
enum ChitTurnStage {
  awaitingPrivacyHandoff,
  selectingChit,
  chitPickedFaceDown,
  roleRevealedPrivately,
  phaseComplete,
}

/// Immutable snapshot of the active game state.
///
/// Designed to be serializable/authoritative in future multiplayer stages.
class GameState {
  const GameState({
    this.players = const [],
    this.roundNumber = 0,
    this.targetRounds = 1,
    this.turnTimerSeconds,
    this.dealerIndex = 0,
    this.phase = GamePhase.setup,
    this.chits = const [],
    this.currentPickerIndex = 0,
    this.chitTurnStage = ChitTurnStage.awaitingPrivacyHandoff,
    this.assignments = const {},
    this.confirmedPlayerIds = const {},
    this.currentSearcherPlayerId,
    this.currentSearcherRole,
    this.targetRole,
    this.latestGuess,
    this.guessHistory = const [],
    this.latestRoundSummary,
    this.roundHistory = const [],
  });

  final List<Player> players;
  final int roundNumber;
  final int targetRounds;
  final int? turnTimerSeconds;
  final int dealerIndex;
  final GamePhase phase;
  final List<Chit> chits;
  final int currentPickerIndex;
  final ChitTurnStage chitTurnStage;
  final Map<String, RoleType> assignments;
  final Set<String> confirmedPlayerIds;
  final String? currentSearcherPlayerId;
  final RoleType? currentSearcherRole;
  final RoleType? targetRole;
  final GuessOutcome? latestGuess;
  final List<GuessOutcome> guessHistory;
  final RoundSummary? latestRoundSummary;
  final List<RoundSummary> roundHistory;

  Player? get currentPicker {
    if (currentPickerIndex < 0 || currentPickerIndex >= players.length) {
      return null;
    }
    return players[currentPickerIndex];
  }

  Player? get kingPlayer => playerWithRole(RoleType.raja);

  Player? get policePlayer => playerWithRole(RoleType.police);

  Player? get thiefPlayer => playerWithRole(RoleType.thief);

  Player? get currentSearcherPlayer => currentSearcherPlayerId == null
      ? null
      : playerById(currentSearcherPlayerId!);

  bool get isChainComplete => targetRole == null && latestGuess != null;

  bool get isMatchComplete => roundNumber >= targetRounds;

  bool get hasBots => players.any((player) => player.isBot);

  int get botPlayerCount => players.where((player) => player.isBot).length;

  int get humanPlayerCount => players.where((player) => !player.isBot).length;

  Player? playerWithRole(RoleType role) {
    for (final entry in assignments.entries) {
      if (entry.value == role) {
        return playerById(entry.key);
      }
    }
    return null;
  }

  Player? playerById(String id) {
    for (final player in players) {
      if (player.id == id) return player;
    }
    return null;
  }

  Chit? get activePickedChit {
    final picker = currentPicker;
    if (picker == null) return null;
    for (final chit in chits) {
      if (chit.pickedByPlayerId == picker.id && !chit.isConfirmed) {
        return chit;
      }
    }
    return null;
  }

  GameState copyWith({
    List<Player>? players,
    int? roundNumber,
    int? targetRounds,
    int? turnTimerSeconds,
    bool clearTurnTimer = false,
    int? dealerIndex,
    GamePhase? phase,
    List<Chit>? chits,
    int? currentPickerIndex,
    ChitTurnStage? chitTurnStage,
    Map<String, RoleType>? assignments,
    Set<String>? confirmedPlayerIds,
    String? currentSearcherPlayerId,
    bool clearCurrentSearcher = false,
    RoleType? currentSearcherRole,
    RoleType? targetRole,
    bool clearTargetRole = false,
    GuessOutcome? latestGuess,
    bool clearLatestGuess = false,
    List<GuessOutcome>? guessHistory,
    RoundSummary? latestRoundSummary,
    bool clearLatestRoundSummary = false,
    List<RoundSummary>? roundHistory,
  }) {
    return GameState(
      players: players ?? this.players,
      roundNumber: roundNumber ?? this.roundNumber,
      targetRounds: targetRounds ?? this.targetRounds,
      turnTimerSeconds:
          clearTurnTimer ? null : (turnTimerSeconds ?? this.turnTimerSeconds),
      dealerIndex: dealerIndex ?? this.dealerIndex,
      phase: phase ?? this.phase,
      chits: chits ?? this.chits,
      currentPickerIndex: currentPickerIndex ?? this.currentPickerIndex,
      chitTurnStage: chitTurnStage ?? this.chitTurnStage,
      assignments: assignments ?? this.assignments,
      confirmedPlayerIds: confirmedPlayerIds ?? this.confirmedPlayerIds,
      currentSearcherPlayerId: clearCurrentSearcher
          ? null
          : (currentSearcherPlayerId ?? this.currentSearcherPlayerId),
      currentSearcherRole: clearCurrentSearcher
          ? null
          : (currentSearcherRole ?? this.currentSearcherRole),
      targetRole: clearTargetRole ? null : (targetRole ?? this.targetRole),
      latestGuess:
          clearLatestGuess ? null : (latestGuess ?? this.latestGuess),
      guessHistory: guessHistory ?? this.guessHistory,
      latestRoundSummary: clearLatestRoundSummary
          ? null
          : (latestRoundSummary ?? this.latestRoundSummary),
      roundHistory: roundHistory ?? this.roundHistory,
    );
  }
}
