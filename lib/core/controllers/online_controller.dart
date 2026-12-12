import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../config/multiplayer_config.dart';
import '../config/supabase_config.dart';
import '../models/online_models.dart';
import '../models/role.dart';
import '../services/custom_card_image_processor.dart';
import '../services/online_socket_service.dart';
import 'custom_card_controller.dart';

typedef AccessTokenProvider = Future<String?> Function();

/// Centralized state controller for Stage 6 Private Online Multiplayer.
class OnlineController extends ChangeNotifier {
  OnlineController({
    OnlineSocketService? socketService,
    AccessTokenProvider? tokenProvider,
    String? serverUrl,
  })  : _socketService = socketService ?? SocketIoOnlineService(),
        _tokenProvider = tokenProvider ?? _defaultSupabaseTokenProvider,
        _overrideServerUrl = serverUrl {
    _statusSub = _socketService.connectionStatusStream.listen((status) {
      final prev = _connectionStatus;
      _connectionStatus = status;
      if (status == OnlineConnectionStatus.connected &&
          prev == OnlineConnectionStatus.reconnecting &&
          _publicState != null) {
        reconnectToRoom();
      }
      notifyListeners();
    });

    _publicSub = _socketService.publicStateStream.listen(_applyPublicState);
    _privateSub = _socketService.privateStateStream.listen(_applyPrivateState);
    _customCardsSub =
        _socketService.customCardsStream.listen(_applyRoomCustomCards);
    _noticeSub = _socketService.noticeStream.listen((msg) {
      _lastNotice = msg;
      notifyListeners();
    });
    _errorSub = _socketService.errorStream.listen((msg) {
      _lastError = msg;
      notifyListeners();
    });
  }

  static Future<String?> _defaultSupabaseTokenProvider() async {
    final client = SupabaseConfig.client;
    if (client == null) return null;
    final session = client.auth.currentSession;
    if (session == null) return null;

    final expiresAtSec = session.expiresAt;
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final expiringSoon =
        expiresAtSec != null && (expiresAtSec - nowSec) <= 60;

    if (session.isExpired || expiringSoon) {
      try {
        final refreshed = await client.auth.refreshSession();
        return refreshed.session?.accessToken ?? session.accessToken;
      } catch (_) {
        return session.isExpired ? null : session.accessToken;
      }
    }
    return session.accessToken;
  }

  final OnlineSocketService _socketService;
  final AccessTokenProvider _tokenProvider;
  final String? _overrideServerUrl;

  StreamSubscription<OnlineConnectionStatus>? _statusSub;
  StreamSubscription<OnlinePublicState>? _publicSub;
  StreamSubscription<OnlinePrivateState>? _privateSub;
  StreamSubscription<Map<String, dynamic>>? _customCardsSub;
  StreamSubscription<String>? _noticeSub;
  StreamSubscription<String>? _errorSub;
  Timer? _countdownTicker;

  OnlineConnectionStatus _connectionStatus = OnlineConnectionStatus.disconnected;
  OnlinePublicState? _publicState;
  OnlinePrivateState? _privateState;
  String? _lastError;
  String? _lastNotice;
  int _serverClockOffsetMs = 0;

  bool _shareMyCustomCards = false;
  bool _showRoomSharedCustomCards = true;
  final Map<RoleType, MemoryImage> _roomSharedPortraits = {};
  List<String> _sharedContributors = const [];

  OnlineConnectionStatus get connectionStatus => _connectionStatus;
  OnlinePublicState? get publicState => _publicState;
  OnlinePrivateState? get privateState => _privateState;
  String? get lastError => _lastError;
  String? get lastNotice => _lastNotice;
  bool get shareMyCustomCards => _shareMyCustomCards;
  bool get showRoomSharedCustomCards => _showRoomSharedCustomCards;
  int get roomSharedCustomCardCount => _roomSharedPortraits.length;
  List<String> get sharedContributors => _sharedContributors;

  String? get activeRoomCode => _publicState?.roomCode;
  RoleType? get mySecretRole => _privateState?.myRole;
  bool get isMyTurn => _privateState?.isMyTurn ?? false;
  bool get isInRoom => _publicState != null;

  bool isHostFor(String? currentUserId) {
    if (currentUserId == null || _publicState == null) return false;
    return _publicState!.hostPlayerId == currentUserId;
  }

  /// Remaining whole seconds computed from server deadline + estimated clock offset.
  int? get remainingTimerSeconds {
    final timer = _publicState?.timer;
    if (timer == null || !timer.enabled || timer.deadlineAt == null) {
      return null;
    }
    final estimatedServerNow =
        DateTime.now().millisecondsSinceEpoch + _serverClockOffsetMs;
    final diffMs = timer.deadlineAt! - estimatedServerNow;
    if (diffMs <= 0) return 0;
    return (diffMs / 1000).ceil();
  }

  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  void clearNotice() {
    _lastNotice = null;
    notifyListeners();
  }

  Future<bool> ensureConnected() async {
    if (_socketService.connectionStatus == OnlineConnectionStatus.connected) {
      return true;
    }

    final resolvedUrl = _overrideServerUrl ?? MultiplayerConfig.serverUrl;
    if (resolvedUrl.isEmpty) {
      _lastError =
          'Multiplayer server URL is not configured for this build.';
      notifyListeners();
      return false;
    }
    if (!kDebugMode && MultiplayerConfig.isLocalDevHost(resolvedUrl)) {
      _lastError =
          'Localhost multiplayer server cannot be used in production builds.';
      notifyListeners();
      return false;
    }

    final token = await _tokenProvider();
    if (token == null || token.isEmpty) {
      _lastError = 'Please log in with your account to play online.';
      notifyListeners();
      return false;
    }

    try {
      await _socketService.connect(serverUrl: resolvedUrl, accessToken: token);
      _lastError = null;
      notifyListeners();
      return true;
    } on TimeoutException catch (e) {
      _lastError = e.message ?? 'Connection to multiplayer server timed out.';
      notifyListeners();
      return false;
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  Future<OnlineActionResult> createRoom(OnlineRoomSettings settings) async {
    final connected = await ensureConnected();
    if (!connected) {
      return OnlineActionResult.failure(
        _lastError ?? 'Could not connect to server.',
      );
    }
    final res = await _socketService.emitWithAck('room:create', {
      'settings': settings.toMap(),
    });
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> joinRoom(String rawCode) async {
    final normalized = rawCode.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(normalized)) {
      return OnlineActionResult.failure(
        'Room code must be 6 letters or digits (e.g., RR7K2P).',
      );
    }

    final connected = await ensureConnected();
    if (!connected) {
      return OnlineActionResult.failure(
        _lastError ?? 'Could not connect to server.',
      );
    }

    final res = await _socketService.emitWithAck('room:join', {
      'roomCode': normalized,
    });
    _handleAckStates(res);
    return res;
  }

  Future<void> leaveRoom() async {
    if (_socketService.connectionStatus == OnlineConnectionStatus.connected) {
      await _socketService.emitWithAck('room:leave');
    }
    _countdownTicker?.cancel();
    _publicState = null;
    _privateState = null;
    _lastError = null;
    _lastNotice = null;
    _clearRoomSharedPortraits();
    _shareMyCustomCards = false;
    _socketService.disconnect();
    notifyListeners();
  }

  /// Resolves the custom card portrait to render in online games:
  /// room-shared portrait (when consented & enabled) -> local user custom card -> null (original).
  ImageProvider? effectivePortraitForRole(
    RoleType role,
    CustomCardController? localCustomCards,
  ) {
    if (_showRoomSharedCustomCards && _roomSharedPortraits.containsKey(role)) {
      return _roomSharedPortraits[role];
    }
    return localCustomCards?.activePortraitForRole(role);
  }

  void setShowRoomSharedCustomCards(bool enabled) {
    if (_showRoomSharedCustomCards == enabled) return;
    _showRoomSharedCustomCards = enabled;
    notifyListeners();
  }

  /// Shares or unshares local custom role portraits ONLY after explicit user consent.
  Future<OnlineActionResult> setCustomCardSharing({
    required bool consent,
    List<Map<String, dynamic>> cards = const [],
  }) async {
    final res = await _socketService.emitWithAck('room:shareCustomCards', {
      'consent': consent,
      'cards': consent ? cards : const <Map<String, dynamic>>[],
    });
    if (res.ok) {
      _shareMyCustomCards = consent;
      notifyListeners();
    } else if (res.error != null) {
      _lastError = res.error;
      notifyListeners();
    }
    return res;
  }

  void _applyRoomCustomCards(Map<String, dynamic> payload) {
    final roomCode = payload['roomCode']?.toString();
    if (_publicState != null &&
        roomCode != null &&
        roomCode != _publicState!.roomCode) {
      return;
    }

    _clearRoomSharedPortraits(notify: false);
    final rawContributors = payload['contributors'];
    if (rawContributors is List) {
      _sharedContributors = rawContributors
          .map((e) => e.toString())
          .where((s) => s.trim().isNotEmpty)
          .toList(growable: false);
    }

    final rawCards = payload['cards'];
    if (rawCards is List) {
      for (final item in rawCards) {
        if (item is! Map) continue;
        final roleName = item['role']?.toString();
        final b64 = item['dataBase64']?.toString();
        if (roleName == null || b64 == null || b64.isEmpty) continue;
        RoleType? role;
        for (final r in RoleType.values) {
          if (r.name == roleName) {
            role = r;
            break;
          }
        }
        if (role == null) continue;
        try {
          final bytes = base64Decode(b64);
          if (bytes.isEmpty ||
              bytes.length > CustomCardImageProcessor.maxOnlineSharedBytes ||
              CustomCardImageProcessor.detectSupportedMimeType(bytes) == null) {
            continue;
          }
          _roomSharedPortraits[role] = MemoryImage(bytes);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  void _clearRoomSharedPortraits({bool notify = false}) {
    for (final img in _roomSharedPortraits.values) {
      img.evict();
    }
    _roomSharedPortraits.clear();
    _sharedContributors = const [];
    if (notify) notifyListeners();
  }

  Future<OnlineActionResult> setReady(bool ready) async {
    final res = await _socketService.emitWithAck(
      ready ? 'room:ready' : 'room:unready',
    );
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> updateSettings(OnlineRoomSettings settings) async {
    final res = await _socketService.emitWithAck('room:updateSettings', {
      'settings': settings.toMap(),
    });
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> fillWithBots({int? targetCount}) async {
    final res = await _socketService.emitWithAck('room:fillBots', {
      'targetCount': ?targetCount,
    });
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> addFillerBot() async {
    final res = await _socketService.emitWithAck('room:addBot', const {});
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> removeFillerBot({String? botId}) async {
    final res = await _socketService.emitWithAck('room:removeBot', {
      'botId': ?botId,
    });
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> startMatch() async {
    final res = await _socketService.emitWithAck('room:startGame');
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> beginHunt() async {
    final res = await _socketService.emitWithAck('game:beginHunt');
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> submitGuess(String guessedPlayerId) async {
    final res = await _socketService.emitWithAck('game:submitGuess', {
      'guessedPlayerId': guessedPlayerId,
      if (_publicState != null) 'stateVersion': _publicState!.stateVersion,
    });
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> continueAfterFeedback() async {
    final res = await _socketService.emitWithAck('game:continue');
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> startNextRound() async {
    final res = await _socketService.emitWithAck('game:nextRound');
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> finishMatch() async {
    final res = await _socketService.emitWithAck('game:finishMatch');
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> returnToLobby() async {
    final res = await _socketService.emitWithAck('room:returnToLobby');
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> requestStateSync() async {
    final res = await _socketService.emitWithAck('game:requestState');
    _handleAckStates(res);
    return res;
  }

  Future<OnlineActionResult> reconnectToRoom() async {
    final res = await _socketService.emitWithAck('player:reconnect', {
      if (_publicState != null) 'roomCode': _publicState!.roomCode,
    });
    _handleAckStates(res);
    return res;
  }

  void _handleAckStates(OnlineActionResult res) {
    if (!res.ok && res.error != null) {
      _lastError = res.error;
    } else if (res.ok) {
      _lastError = null;
    }
    if (res.publicState != null) {
      _applyPublicState(res.publicState!);
    }
    if (res.privateState != null) {
      _applyPrivateState(res.privateState!);
    }
    notifyListeners();
  }

  void _applyPublicState(OnlinePublicState next) {
    // Reject stale updates for the same room
    if (_publicState != null &&
        _publicState!.roomCode == next.roomCode &&
        next.stateVersion < _publicState!.stateVersion) {
      return;
    }

    if (next.timer.serverNow != null) {
      _serverClockOffsetMs =
          next.timer.serverNow! - DateTime.now().millisecondsSinceEpoch;
    }

    _publicState = next;
    _syncCountdownTicker();
    notifyListeners();
  }

  void _applyPrivateState(OnlinePrivateState next) {
    if (_privateState != null &&
        _privateState!.roomCode == next.roomCode &&
        next.stateVersion < _privateState!.stateVersion) {
      return;
    }
    _privateState = next;
    notifyListeners();
  }

  void _syncCountdownTicker() {
    final timer = _publicState?.timer;
    if (timer != null &&
        timer.enabled &&
        timer.deadlineAt != null &&
        (_publicState?.phase == OnlineGamePhase.rankHunt ||
            _publicState?.phase == OnlineGamePhase.guessFeedback)) {
      _countdownTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        notifyListeners();
      });
    } else {
      _countdownTicker?.cancel();
      _countdownTicker = null;
    }
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    _statusSub?.cancel();
    _publicSub?.cancel();
    _privateSub?.cancel();
    _customCardsSub?.cancel();
    _noticeSub?.cancel();
    _errorSub?.cancel();
    _clearRoomSharedPortraits();
    _socketService.dispose();
    super.dispose();
  }
}
