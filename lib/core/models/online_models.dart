import '../constants/game_constants.dart';
import 'role.dart';

enum OnlineConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

enum OnlineRoomStatus {
  waiting,
  ready,
  starting,
  playing,
  roundFinished,
  matchFinished,
  closed,
}

enum OnlineGamePhase {
  lobby,
  roleReveal,
  rankHunt,
  guessFeedback,
  roundResult,
  matchResult,
}

RoleType? parseOnlineRole(Object? raw) {
  if (raw is! String) return null;
  for (final role in RoleType.values) {
    if (role.name == raw) return role;
  }
  return null;
}

OnlineRoomStatus parseRoomStatus(Object? raw) {
  switch (raw) {
    case 'ready':
      return OnlineRoomStatus.ready;
    case 'starting':
      return OnlineRoomStatus.starting;
    case 'playing':
      return OnlineRoomStatus.playing;
    case 'round_finished':
      return OnlineRoomStatus.roundFinished;
    case 'match_finished':
      return OnlineRoomStatus.matchFinished;
    case 'closed':
      return OnlineRoomStatus.closed;
    case 'waiting':
    default:
      return OnlineRoomStatus.waiting;
  }
}

OnlineGamePhase parseOnlinePhase(Object? raw) {
  switch (raw) {
    case 'role_reveal':
      return OnlineGamePhase.roleReveal;
    case 'rank_hunt':
      return OnlineGamePhase.rankHunt;
    case 'guess_feedback':
      return OnlineGamePhase.guessFeedback;
    case 'round_result':
      return OnlineGamePhase.roundResult;
    case 'match_result':
      return OnlineGamePhase.matchResult;
    case 'lobby':
    default:
      return OnlineGamePhase.lobby;
  }
}

class OnlineScoringConfig {
  const OnlineScoringConfig({
    this.raja = 1000,
    this.rani = 500,
    this.rajkumar = 400,
    this.mantri = 300,
    this.senapati = 250,
    this.soldier = 200,
    this.policeCatch = GameConstants.policeCatchPoints,
    this.thiefEscape = GameConstants.thiefEscapePoints,
  });

  final int raja;
  final int rani;
  final int rajkumar;
  final int mantri;
  final int senapati;
  final int soldier;
  final int policeCatch;
  final int thiefEscape;

  static const OnlineScoringConfig defaults = OnlineScoringConfig();

  factory OnlineScoringConfig.fromMap(Map<String, dynamic> map) {
    return OnlineScoringConfig(
      raja: (map['raja'] as num?)?.toInt() ?? 1000,
      rani: (map['rani'] as num?)?.toInt() ?? 500,
      rajkumar: (map['rajkumar'] as num?)?.toInt() ?? 400,
      mantri: (map['mantri'] as num?)?.toInt() ?? 300,
      senapati: (map['senapati'] as num?)?.toInt() ?? 250,
      soldier: (map['soldier'] as num?)?.toInt() ?? 200,
      policeCatch: (map['policeCatch'] as num?)?.toInt() ?? 100,
      thiefEscape: (map['thiefEscape'] as num?)?.toInt() ?? 100,
    );
  }

  Map<String, dynamic> toMap() => {
        'raja': raja,
        'rani': rani,
        'rajkumar': rajkumar,
        'mantri': mantri,
        'senapati': senapati,
        'soldier': soldier,
        'policeCatch': policeCatch,
        'thiefEscape': thiefEscape,
      };
}

class OnlineRoomSettings {
  const OnlineRoomSettings({
    this.targetRounds = 1,
    this.turnTimerSeconds,
    this.useCustomScoring = false,
    this.scoring = OnlineScoringConfig.defaults,
  });

  final int targetRounds;
  final int? turnTimerSeconds;
  final bool useCustomScoring;
  final OnlineScoringConfig scoring;

  factory OnlineRoomSettings.fromMap(Map<String, dynamic> map) {
    final scoringMap = map['scoring'];
    return OnlineRoomSettings(
      targetRounds: (map['targetRounds'] as num?)?.toInt() ?? 1,
      turnTimerSeconds: (map['turnTimerSeconds'] as num?)?.toInt(),
      useCustomScoring: (map['useCustomScoring'] as bool?) ?? false,
      scoring: scoringMap is Map<String, dynamic>
          ? OnlineScoringConfig.fromMap(scoringMap)
          : OnlineScoringConfig.defaults,
    );
  }

  Map<String, dynamic> toMap() => {
        'targetRounds': targetRounds,
        'turnTimerSeconds': turnTimerSeconds,
        'useCustomScoring': useCustomScoring,
        'scoring': scoring.toMap(),
      };

  OnlineRoomSettings copyWith({
    int? targetRounds,
    int? Function()? turnTimerSeconds,
    bool? useCustomScoring,
    OnlineScoringConfig? scoring,
  }) {
    return OnlineRoomSettings(
      targetRounds: targetRounds ?? this.targetRounds,
      turnTimerSeconds:
          turnTimerSeconds != null ? turnTimerSeconds() : this.turnTimerSeconds,
      useCustomScoring: useCustomScoring ?? this.useCustomScoring,
      scoring: scoring ?? this.scoring,
    );
  }
}

class OnlinePlayer {
  const OnlinePlayer({
    required this.id,
    required this.username,
    required this.displayName,
    required this.avatarId,
    required this.seatIndex,
    required this.isHost,
    required this.isReady,
    required this.isConnected,
    required this.totalScore,
    this.isBot = false,
    this.botPersonality,
  });

  final String id;
  final String username;
  final String displayName;
  final String avatarId;
  final int seatIndex;
  final bool isHost;
  final bool isReady;
  final bool isConnected;
  final int totalScore;
  final bool isBot;
  final String? botPersonality;

  factory OnlinePlayer.fromMap(Map<String, dynamic> map) {
    return OnlinePlayer(
      id: map['id'] as String? ?? '',
      username: map['username'] as String? ?? 'player',
      displayName: map['displayName'] as String? ?? 'Player',
      avatarId: map['avatarId'] as String? ?? 'raja',
      seatIndex: (map['seatIndex'] as num?)?.toInt() ?? 0,
      isHost: (map['isHost'] as bool?) ?? false,
      isReady: (map['isReady'] as bool?) ?? false,
      isConnected: (map['isConnected'] as bool?) ?? true,
      totalScore: (map['totalScore'] as num?)?.toInt() ?? 0,
      isBot: (map['isBot'] as bool?) ?? false,
      botPersonality: map['botPersonality'] as String?,
    );
  }
}

class OnlineGuessOutcome {
  const OnlineGuessOutcome({
    required this.searcherPlayerId,
    required this.searcherRole,
    required this.targetRole,
    required this.guessedPlayerId,
    required this.revealedGuessedRole,
    required this.isCorrect,
    required this.cardsSwapped,
    required this.timedOut,
    this.nextSearcherPlayerId,
    this.nextSearcherRole,
    this.nextTargetRole,
  });

  final String searcherPlayerId;
  final RoleType searcherRole;
  final RoleType targetRole;
  final String guessedPlayerId;
  final RoleType? revealedGuessedRole;
  final bool isCorrect;
  final bool cardsSwapped;
  final bool timedOut;
  final String? nextSearcherPlayerId;
  final RoleType? nextSearcherRole;
  final RoleType? nextTargetRole;

  factory OnlineGuessOutcome.fromMap(Map<String, dynamic> map) {
    return OnlineGuessOutcome(
      searcherPlayerId: map['searcherPlayerId'] as String? ?? '',
      searcherRole: parseOnlineRole(map['searcherRole']) ?? RoleType.raja,
      targetRole: parseOnlineRole(map['targetRole']) ?? RoleType.rani,
      guessedPlayerId: map['guessedPlayerId'] as String? ?? '',
      revealedGuessedRole: parseOnlineRole(map['revealedGuessedRole']),
      isCorrect: (map['isCorrect'] as bool?) ?? false,
      cardsSwapped: (map['cardsSwapped'] as bool?) ?? false,
      timedOut: (map['timedOut'] as bool?) ?? false,
      nextSearcherPlayerId: map['nextSearcherPlayerId'] as String?,
      nextSearcherRole: parseOnlineRole(map['nextSearcherRole']),
      nextTargetRole: parseOnlineRole(map['nextTargetRole']),
    );
  }
}

class OnlinePlayerRoundScore {
  const OnlinePlayerRoundScore({
    required this.playerId,
    required this.playerName,
    required this.avatarId,
    required this.role,
    required this.pointsEarned,
    required this.cumulativeScore,
  });

  final String playerId;
  final String playerName;
  final String avatarId;
  final RoleType role;
  final int pointsEarned;
  final int cumulativeScore;

  factory OnlinePlayerRoundScore.fromMap(Map<String, dynamic> map) {
    return OnlinePlayerRoundScore(
      playerId: map['playerId'] as String? ?? '',
      playerName: map['playerName'] as String? ?? 'Player',
      avatarId: map['avatarId'] as String? ?? 'raja',
      role: parseOnlineRole(map['role']) ?? RoleType.thief,
      pointsEarned: (map['pointsEarned'] as num?)?.toInt() ?? 0,
      cumulativeScore: (map['cumulativeScore'] as num?)?.toInt() ?? 0,
    );
  }
}

class OnlineRoundSummary {
  const OnlineRoundSummary({
    required this.roundNumber,
    required this.thiefCaught,
    required this.timedOut,
    required this.playerScores,
  });

  final int roundNumber;
  final bool thiefCaught;
  final bool timedOut;
  final List<OnlinePlayerRoundScore> playerScores;

  factory OnlineRoundSummary.fromMap(Map<String, dynamic> map) {
    final scoresRaw = (map['playerScores'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(OnlinePlayerRoundScore.fromMap)
        .toList(growable: false);

    return OnlineRoundSummary(
      roundNumber: (map['roundNumber'] as num?)?.toInt() ?? 1,
      thiefCaught: (map['thiefCaught'] as bool?) ?? false,
      timedOut: (map['timedOut'] as bool?) ?? false,
      playerScores: scoresRaw,
    );
  }
}

class OnlineRankedPlayer {
  const OnlineRankedPlayer({
    required this.rank,
    required this.playerId,
    required this.displayName,
    required this.username,
    required this.avatarId,
    required this.totalScore,
    required this.lastRoundRole,
    required this.isWinner,
  });

  final int rank;
  final String playerId;
  final String displayName;
  final String username;
  final String avatarId;
  final int totalScore;
  final RoleType? lastRoundRole;
  final bool isWinner;

  factory OnlineRankedPlayer.fromMap(Map<String, dynamic> map) {
    return OnlineRankedPlayer(
      rank: (map['rank'] as num?)?.toInt() ?? 1,
      playerId: map['playerId'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Player',
      username: map['username'] as String? ?? 'player',
      avatarId: map['avatarId'] as String? ?? 'raja',
      totalScore: (map['totalScore'] as num?)?.toInt() ?? 0,
      lastRoundRole: parseOnlineRole(map['lastRoundRole']),
      isWinner: (map['isWinner'] as bool?) ?? false,
    );
  }
}

class OnlineMatchResult {
  const OnlineMatchResult({
    required this.rankings,
    required this.winnerIds,
    required this.roundsPlayed,
    required this.hasSharedWinners,
  });

  final List<OnlineRankedPlayer> rankings;
  final List<String> winnerIds;
  final int roundsPlayed;
  final bool hasSharedWinners;

  factory OnlineMatchResult.fromMap(Map<String, dynamic> map) {
    final rankings = (map['rankings'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(OnlineRankedPlayer.fromMap)
        .toList(growable: false);
    final winners = (map['winnerIds'] as List<dynamic>? ?? [])
        .whereType<String>()
        .toList(growable: false);
    return OnlineMatchResult(
      rankings: rankings,
      winnerIds: winners,
      roundsPlayed: (map['roundsPlayed'] as num?)?.toInt() ?? 1,
      hasSharedWinners: (map['hasSharedWinners'] as bool?) ?? winners.length > 1,
    );
  }
}

class OnlineTimerSnapshot {
  const OnlineTimerSnapshot({
    required this.enabled,
    this.durationSeconds,
    this.startedAt,
    this.deadlineAt,
    this.serverNow,
  });

  final bool enabled;
  final int? durationSeconds;
  final int? startedAt;
  final int? deadlineAt;
  final int? serverNow;

  factory OnlineTimerSnapshot.fromMap(Map<String, dynamic> map) {
    return OnlineTimerSnapshot(
      enabled: (map['enabled'] as bool?) ?? false,
      durationSeconds: (map['durationSeconds'] as num?)?.toInt(),
      startedAt: (map['startedAt'] as num?)?.toInt(),
      deadlineAt: (map['deadlineAt'] as num?)?.toInt(),
      serverNow: (map['serverNow'] as num?)?.toInt(),
    );
  }
}

class OnlinePublicState {
  const OnlinePublicState({
    required this.roomCode,
    required this.roomStatus,
    required this.phase,
    required this.stateVersion,
    required this.hostPlayerId,
    required this.settings,
    required this.players,
    required this.roundNumber,
    required this.targetRounds,
    required this.dealerIndex,
    this.kingPlayerId,
    this.confirmedPlayerIds = const [],
    this.confirmedRoles = const {},
    this.currentSearcherPlayerId,
    this.currentSearcherRole,
    this.targetRole,
    this.latestGuess,
    this.latestRoundSummary,
    this.matchResult,
    this.timer = const OnlineTimerSnapshot(enabled: false),
  });

  final String roomCode;
  final OnlineRoomStatus roomStatus;
  final OnlineGamePhase phase;
  final int stateVersion;
  final String hostPlayerId;
  final OnlineRoomSettings settings;
  final List<OnlinePlayer> players;
  final int roundNumber;
  final int targetRounds;
  final int dealerIndex;
  final String? kingPlayerId;
  final List<String> confirmedPlayerIds;
  final Map<String, RoleType> confirmedRoles;
  final String? currentSearcherPlayerId;
  final RoleType? currentSearcherRole;
  final RoleType? targetRole;
  final OnlineGuessOutcome? latestGuess;
  final OnlineRoundSummary? latestRoundSummary;
  final OnlineMatchResult? matchResult;
  final OnlineTimerSnapshot timer;

  OnlinePlayer? playerById(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  int get humanCount => players.where((p) => !p.isBot).length;
  int get botCount => players.where((p) => p.isBot).length;

  bool get canHostStart =>
      players.length >= GameConstants.minPlayers &&
      players.length <= GameConstants.maxPlayers &&
      players.every((p) => p.isConnected && p.isReady);

  factory OnlinePublicState.fromMap(Map<String, dynamic> map) {
    final settingsRaw = map['settings'];
    final playersRaw = (map['players'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(OnlinePlayer.fromMap)
        .toList(growable: false);

    final confirmedMap = <String, RoleType>{};
    final rawConfirmedRoles = map['confirmedRoles'];
    if (rawConfirmedRoles is Map) {
      rawConfirmedRoles.forEach((k, v) {
        final role = parseOnlineRole(v);
        if (k is String && role != null) {
          confirmedMap[k] = role;
        }
      });
    }

    return OnlinePublicState(
      roomCode: map['roomCode'] as String? ?? '',
      roomStatus: parseRoomStatus(map['roomStatus']),
      phase: parseOnlinePhase(map['phase']),
      stateVersion: (map['stateVersion'] as num?)?.toInt() ?? 0,
      hostPlayerId: map['hostPlayerId'] as String? ?? '',
      settings: settingsRaw is Map<String, dynamic>
          ? OnlineRoomSettings.fromMap(settingsRaw)
          : const OnlineRoomSettings(),
      players: playersRaw,
      roundNumber: (map['roundNumber'] as num?)?.toInt() ?? 0,
      targetRounds: (map['targetRounds'] as num?)?.toInt() ?? 1,
      dealerIndex: (map['dealerIndex'] as num?)?.toInt() ?? 0,
      kingPlayerId: map['kingPlayerId'] as String?,
      confirmedPlayerIds: (map['confirmedPlayerIds'] as List<dynamic>? ?? [])
          .whereType<String>()
          .toList(growable: false),
      confirmedRoles: confirmedMap,
      currentSearcherPlayerId: map['currentSearcherPlayerId'] as String?,
      currentSearcherRole: parseOnlineRole(map['currentSearcherRole']),
      targetRole: parseOnlineRole(map['targetRole']),
      latestGuess: map['latestGuess'] is Map<String, dynamic>
          ? OnlineGuessOutcome.fromMap(map['latestGuess'] as Map<String, dynamic>)
          : null,
      latestRoundSummary: map['latestRoundSummary'] is Map<String, dynamic>
          ? OnlineRoundSummary.fromMap(
              map['latestRoundSummary'] as Map<String, dynamic>,
            )
          : null,
      matchResult: map['matchResult'] is Map<String, dynamic>
          ? OnlineMatchResult.fromMap(map['matchResult'] as Map<String, dynamic>)
          : null,
      timer: map['timer'] is Map<String, dynamic>
          ? OnlineTimerSnapshot.fromMap(map['timer'] as Map<String, dynamic>)
          : const OnlineTimerSnapshot(enabled: false),
    );
  }
}

class OnlinePrivateState {
  const OnlinePrivateState({
    required this.roomCode,
    required this.playerId,
    required this.stateVersion,
    required this.roundNumber,
    this.myRole,
    this.isMyTurn = false,
    this.mustFindRole,
    this.instruction,
  });

  final String roomCode;
  final String playerId;
  final int stateVersion;
  final int roundNumber;
  final RoleType? myRole;
  final bool isMyTurn;
  final RoleType? mustFindRole;
  final String? instruction;

  factory OnlinePrivateState.fromMap(Map<String, dynamic> map) {
    return OnlinePrivateState(
      roomCode: map['roomCode'] as String? ?? '',
      playerId: map['playerId'] as String? ?? '',
      stateVersion: (map['stateVersion'] as num?)?.toInt() ?? 0,
      roundNumber: (map['roundNumber'] as num?)?.toInt() ?? 0,
      myRole: parseOnlineRole(map['myRole']),
      isMyTurn: (map['isMyTurn'] as bool?) ?? false,
      mustFindRole: parseOnlineRole(map['mustFindRole']),
      instruction: map['instruction'] as String?,
    );
  }
}

class OnlineActionResult {
  const OnlineActionResult({
    required this.ok,
    this.error,
    this.code,
    this.roomCode,
    this.publicState,
    this.privateState,
  });

  final bool ok;
  final String? error;
  final String? code;
  final String? roomCode;
  final OnlinePublicState? publicState;
  final OnlinePrivateState? privateState;

  factory OnlineActionResult.failure(String error, {String? code}) {
    return OnlineActionResult(ok: false, error: error, code: code);
  }

  factory OnlineActionResult.fromAck(dynamic ack) {
    if (ack is! Map) {
      return OnlineActionResult.failure('Invalid response from game server.');
    }
    final map = Map<String, dynamic>.from(ack);
    final pubRaw = map['publicState'];
    final privRaw = map['privateState'];
    return OnlineActionResult(
      ok: (map['ok'] as bool?) ?? false,
      error: map['error'] as String?,
      code: map['code'] as String?,
      roomCode: map['roomCode'] as String?,
      publicState: pubRaw is Map
          ? OnlinePublicState.fromMap(Map<String, dynamic>.from(pubRaw))
          : null,
      privateState: privRaw is Map
          ? OnlinePrivateState.fromMap(Map<String, dynamic>.from(privRaw))
          : null,
    );
  }
}
