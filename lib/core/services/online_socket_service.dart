import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../models/online_models.dart';

/// Abstract Socket.IO transport interface so OnlineController is cleanly testable.
abstract class OnlineSocketService {
  Stream<OnlineConnectionStatus> get connectionStatusStream;
  Stream<OnlinePublicState> get publicStateStream;
  Stream<OnlinePrivateState> get privateStateStream;
  Stream<Map<String, dynamic>> get customCardsStream;
  Stream<String> get noticeStream;
  Stream<String> get errorStream;

  OnlineConnectionStatus get connectionStatus;

  Future<void> connect({
    required String serverUrl,
    required String accessToken,
  });

  Future<OnlineActionResult> emitWithAck(
    String event, [
    Map<String, dynamic>? payload,
  ]);

  void disconnect();
  void dispose();
}

/// Real Socket.IO client connecting to the Node.js TypeScript multiplayer backend.
class SocketIoOnlineService implements OnlineSocketService {
  SocketIoOnlineService({
    this.connectTimeout = const Duration(seconds: 35),
    this.ackTimeout = const Duration(seconds: 10),
  });

  final Duration connectTimeout;
  final Duration ackTimeout;
  final _statusController = StreamController<OnlineConnectionStatus>.broadcast();
  final _publicController = StreamController<OnlinePublicState>.broadcast();
  final _privateController = StreamController<OnlinePrivateState>.broadcast();
  final _customCardsController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _noticeController = StreamController<String>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  io.Socket? _socket;
  OnlineConnectionStatus _status = OnlineConnectionStatus.disconnected;

  @override
  Stream<OnlineConnectionStatus> get connectionStatusStream =>
      _statusController.stream;

  @override
  Stream<OnlinePublicState> get publicStateStream => _publicController.stream;

  @override
  Stream<OnlinePrivateState> get privateStateStream => _privateController.stream;

  @override
  Stream<Map<String, dynamic>> get customCardsStream =>
      _customCardsController.stream;

  @override
  Stream<String> get noticeStream => _noticeController.stream;

  @override
  Stream<String> get errorStream => _errorController.stream;

  @override
  OnlineConnectionStatus get connectionStatus => _status;

  void _setStatus(OnlineConnectionStatus next) {
    _status = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  @override
  Future<void> connect({
    required String serverUrl,
    required String accessToken,
  }) async {
    disconnect();
    _setStatus(OnlineConnectionStatus.connecting);

    final completer = Completer<void>();

    final socket = io.io(
      serverUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setAuth({'token': accessToken})
          .enableForceNew()
          .enableReconnection()
          .setReconnectionAttempts(10)
          .setReconnectionDelay(1000)
          .setReconnectionDelayMax(5000)
          .disableAutoConnect()
          .build(),
    );

    _socket = socket;

    socket.onConnect((_) {
      _setStatus(OnlineConnectionStatus.connected);
      if (!completer.isCompleted) completer.complete();
    });

    socket.onReconnect((_) {
      _setStatus(OnlineConnectionStatus.connected);
      _noticeController.add('Reconnected to royal room.');
    });

    socket.onReconnectAttempt((_) {
      _setStatus(OnlineConnectionStatus.reconnecting);
    });

    socket.onDisconnect((_) {
      if (_socket != null) {
        _setStatus(OnlineConnectionStatus.reconnecting);
      } else {
        _setStatus(OnlineConnectionStatus.disconnected);
      }
    });

    socket.onConnectError((err) {
      debugPrint('[SocketIoOnlineService] connect_error: $err');
      _setStatus(OnlineConnectionStatus.disconnected);
      final raw = err is Map
          ? (err['message']?.toString() ?? 'Connection refused.')
          : err.toString();
      final msg = _formatConnectionError(raw);
      if (!completer.isCompleted) {
        completer.completeError(Exception(msg));
      } else if (!_errorController.isClosed) {
        _errorController.add(msg);
      }
    });

    void handlePublicState(dynamic data) {
      if (data is Map && !_publicController.isClosed) {
        _publicController.add(
          OnlinePublicState.fromMap(Map<String, dynamic>.from(data)),
        );
      }
    }

    socket.on('room:updated', handlePublicState);
    socket.on('game:state', handlePublicState);

    socket.on('game:privateState', (data) {
      if (data is Map && !_privateController.isClosed) {
        _privateController.add(
          OnlinePrivateState.fromMap(Map<String, dynamic>.from(data)),
        );
      }
    });

    socket.on('room:customCardsUpdated', (data) {
      if (data is Map && !_customCardsController.isClosed) {
        _customCardsController.add(Map<String, dynamic>.from(data));
      }
    });

    socket.on('room:hostChanged', (data) {
      if (data is Map && !_noticeController.isClosed) {
        final name = data['hostName']?.toString() ?? 'Another player';
        _noticeController.add('$name is now the room host.');
      }
    });

    socket.on('room:error', (data) {
      if (data is Map && !_errorController.isClosed) {
        _errorController.add(data['message']?.toString() ?? 'Room error.');
      }
    });

    socket.on('game:error', (data) {
      if (data is Map && !_errorController.isClosed) {
        _errorController.add(data['message']?.toString() ?? 'Game error.');
      }
    });

    socket.connect();

    return completer.future.timeout(
      connectTimeout,
      onTimeout: () {
        if (_status != OnlineConnectionStatus.connected) {
          disconnect();
          throw TimeoutException(
            'Unable to reach the multiplayer server right now. The server may still be waking up — please try again.',
          );
        }
      },
    );
  }

  String _formatConnectionError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('unauthorized') ||
        lower.contains('jwt') ||
        lower.contains('token') ||
        lower.contains('expired') ||
        lower.contains('missing bearer')) {
      return 'Your session is unauthorized or expired. Please sign in again.';
    }
    if (lower.contains('socketexception') ||
        lower.contains('handshakeexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection refused') ||
        lower.contains('timed out')) {
      return 'Unable to connect to the multiplayer server. Please check your internet connection and try again.';
    }
    return raw.isEmpty ? 'Connection to multiplayer server failed.' : raw;
  }

  @override
  Future<OnlineActionResult> emitWithAck(
    String event, [
    Map<String, dynamic>? payload,
  ]) async {
    final socket = _socket;
    if (socket == null || !socket.connected) {
      return OnlineActionResult.failure(
        _status == OnlineConnectionStatus.reconnecting
            ? 'Reconnecting to the multiplayer server... Please wait and try again.'
            : 'Not connected to the multiplayer server.',
      );
    }

    final completer = Completer<OnlineActionResult>();
    socket.emitWithAck(
      event,
      payload ?? <String, dynamic>{},
      ack: (dynamic response) {
        if (!completer.isCompleted) {
          completer.complete(OnlineActionResult.fromAck(response));
        }
      },
    );

    final effectiveTimeout = event == 'room:shareCustomCards'
        ? const Duration(seconds: 25)
        : ackTimeout;
    return completer.future.timeout(
      effectiveTimeout,
      onTimeout: () => OnlineActionResult.failure(
        'Server request timed out. Please check your connection and try again.',
      ),
    );
  }

  @override
  void disconnect() {
    final s = _socket;
    _socket = null;
    s?.dispose();
    _setStatus(OnlineConnectionStatus.disconnected);
  }

  @override
  void dispose() {
    disconnect();
    _statusController.close();
    _publicController.close();
    _privateController.close();
    _customCardsController.close();
    _noticeController.close();
    _errorController.close();
  }
}
