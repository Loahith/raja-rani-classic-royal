import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raja_rani_classic_royal/app/app.dart';
import 'package:raja_rani_classic_royal/app/routes.dart';
import 'package:raja_rani_classic_royal/core/config/multiplayer_config.dart';
import 'package:raja_rani_classic_royal/core/controllers/account_controller.dart';
import 'package:raja_rani_classic_royal/core/controllers/game_controller.dart';
import 'package:raja_rani_classic_royal/core/controllers/online_controller.dart';
import 'package:raja_rani_classic_royal/core/models/app_settings.dart';
import 'package:raja_rani_classic_royal/core/models/online_models.dart';
import 'package:raja_rani_classic_royal/core/models/role.dart';
import 'package:raja_rani_classic_royal/core/services/audio_service.dart';
import 'package:raja_rani_classic_royal/core/services/auth_service.dart';
import 'package:raja_rani_classic_royal/core/services/online_socket_service.dart';
import 'package:raja_rani_classic_royal/core/services/profile_service.dart';
import 'package:raja_rani_classic_royal/core/services/settings_storage.dart';
import 'package:raja_rani_classic_royal/features/online/join_room_screen.dart';
import 'package:raja_rani_classic_royal/features/online/online_gameplay_screen.dart';
import 'package:raja_rani_classic_royal/features/online/online_lobby_screen.dart';
import 'package:raja_rani_classic_royal/features/online/online_menu_screen.dart';

class FakeOnlineSocketService implements OnlineSocketService {
  final _statusController =
      StreamController<OnlineConnectionStatus>.broadcast();
  final _publicController = StreamController<OnlinePublicState>.broadcast();
  final _privateController = StreamController<OnlinePrivateState>.broadcast();
  final _customCardsController =
      StreamController<Map<String, dynamic>>.broadcast();
  final _noticeController = StreamController<String>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  OnlineConnectionStatus _status = OnlineConnectionStatus.disconnected;
  final List<(String, Map<String, dynamic>)> emittedEvents = [];
  OnlineActionResult Function(String event, Map<String, dynamic> payload)?
      onEmit;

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

  void pushPublicState(OnlinePublicState state) =>
      _publicController.add(state);

  void pushPrivateState(OnlinePrivateState state) =>
      _privateController.add(state);

  void pushCustomCards(Map<String, dynamic> payload) =>
      _customCardsController.add(payload);

  void pushStatus(OnlineConnectionStatus next) {
    _status = next;
    _statusController.add(next);
  }

  @override
  Future<void> connect({
    required String serverUrl,
    required String accessToken,
  }) async {
    pushStatus(OnlineConnectionStatus.connected);
  }

  @override
  Future<OnlineActionResult> emitWithAck(
    String event, [
    Map<String, dynamic>? payload,
  ]) async {
    final safePayload = payload ?? <String, dynamic>{};
    emittedEvents.add((event, safePayload));
    if (onEmit != null) {
      return onEmit!(event, safePayload);
    }
    return const OnlineActionResult(ok: true);
  }

  @override
  void disconnect() {
    pushStatus(OnlineConnectionStatus.disconnected);
  }

  @override
  void dispose() {
    _statusController.close();
    _publicController.close();
    _privateController.close();
    _customCardsController.close();
    _noticeController.close();
    _errorController.close();
  }
}

List<OnlinePlayer> _samplePlayers({
  int count = 4,
  bool allReady = false,
}) {
  return List.generate(
    count,
    (i) => OnlinePlayer(
      id: 'user_${i + 1}',
      username: 'player_${i + 1}',
      displayName: 'Noble ${i + 1}',
      avatarId: 'raja',
      seatIndex: i,
      isHost: i == 0,
      isReady: i == 0 ? true : allReady,
      isConnected: true,
      totalScore: 0,
    ),
  );
}

void main() {
  group('Stage 6 — Online Multiplayer Controller & Models Tests', () {
    late FakeOnlineSocketService fakeSocket;
    late OnlineController onlineController;

    setUp(() {
      fakeSocket = FakeOnlineSocketService();
      onlineController = OnlineController(
        socketService: fakeSocket,
        tokenProvider: () async => 'valid-test-jwt',
        serverUrl: 'http://localhost:4000',
      );
    });

    tearDown(() {
      onlineController.dispose();
    });

    test('Rejects malformed room codes locally before network call', () async {
      final res = await onlineController.joinRoom('AB');
      expect(res.ok, isFalse);
      expect(res.error, contains('6 letters or digits'));
      expect(fakeSocket.emittedEvents, isEmpty);
    });

    test('Rejects stale stateVersion snapshots and preserves monotonic state',
        () async {
      final s2 = OnlinePublicState(
        roomCode: 'RR7K2P',
        roomStatus: OnlineRoomStatus.playing,
        phase: OnlineGamePhase.rankHunt,
        stateVersion: 5,
        hostPlayerId: 'user_1',
        settings: const OnlineRoomSettings(),
        players: _samplePlayers(allReady: true),
        roundNumber: 1,
        targetRounds: 1,
        dealerIndex: 0,
      );
      fakeSocket.pushPublicState(s2);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(onlineController.publicState?.stateVersion, 5);

      // Older version 3 arrives late -> ignored
      final stale = OnlinePublicState(
        roomCode: 'RR7K2P',
        roomStatus: OnlineRoomStatus.waiting,
        phase: OnlineGamePhase.lobby,
        stateVersion: 3,
        hostPlayerId: 'user_1',
        settings: const OnlineRoomSettings(),
        players: _samplePlayers(),
        roundNumber: 0,
        targetRounds: 1,
        dealerIndex: 0,
      );
      fakeSocket.pushPublicState(stale);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(onlineController.publicState?.stateVersion, 5);
      expect(onlineController.publicState?.phase, OnlineGamePhase.rankHunt);
    });

    test('Computes synchronized remaining timer seconds from server deadline',
        () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'RR7K2P',
          roomStatus: OnlineRoomStatus.playing,
          phase: OnlineGamePhase.rankHunt,
          stateVersion: 2,
          hostPlayerId: 'user_1',
          settings: const OnlineRoomSettings(turnTimerSeconds: 60),
          players: _samplePlayers(allReady: true),
          roundNumber: 1,
          targetRounds: 1,
          dealerIndex: 0,
          timer: OnlineTimerSnapshot(
            enabled: true,
            durationSeconds: 60,
            startedAt: now,
            deadlineAt: now + 45000,
            serverNow: now,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final rem = onlineController.remainingTimerSeconds;
      expect(rem, isNotNull);
      expect(rem! >= 43 && rem <= 46, isTrue);
    });
  });

  group('Stage 6 — Online Multiplayer UI Screen Tests', () {
    late FakeOnlineSocketService fakeSocket;
    late OnlineController onlineController;
    late AccountController accountController;
    late GameController gameController;

    setUp(() async {
      fakeSocket = FakeOnlineSocketService();
      onlineController = OnlineController(
        socketService: fakeSocket,
        tokenProvider: () async => 'valid-test-jwt',
        serverUrl: 'http://localhost:4000',
      );
      final profileService = InMemoryProfileService();
      accountController = AccountController(
        authService: InMemoryAuthService(profileService: profileService),
        profileService: profileService,
      );
      await accountController.initialize();
      gameController = GameController(
        settingsStorage: InMemorySettingsStorage(const AppSettings()),
        audioService: NoopAudioService(),
      );
      await gameController.initialize();
    });

    tearDown(() {
      onlineController.dispose();
      accountController.dispose();
      gameController.dispose();
    });

    testWidgets('HomeScreen navigates to OnlineMenuScreen and requires login for Guest',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: MaterialApp(
                initialRoute: AppRoutes.home,
                onGenerateRoute: AppRoutes.onGenerateRoute,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      await tester.tap(find.byKey(const ValueKey('home_online_button')));
      await tester.pumpAndSettle();

      expect(find.text('Private Online Court'), findsOneWidget);
      expect(find.text('Google Account Required'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('online_require_login_button')),
        findsOneWidget,
      );
    });

    testWidgets('Authenticated player creates private room directly into OnlineLobbyScreen',
        (tester) async {
      await accountController.signInWithGoogle();
      final createdState = OnlinePublicState(
        roomCode: 'RR7K2P',
        roomStatus: OnlineRoomStatus.waiting,
        phase: OnlineGamePhase.lobby,
        stateVersion: 1,
        hostPlayerId: 'user_1',
        settings: const OnlineRoomSettings(),
        players: _samplePlayers(count: 1),
        roundNumber: 0,
        targetRounds: 1,
        dealerIndex: 0,
      );
      fakeSocket.onEmit = (event, payload) {
        if (event == 'room:create') {
          return OnlineActionResult(
            ok: true,
            roomCode: 'RR7K2P',
            publicState: createdState,
          );
        }
        return const OnlineActionResult(ok: true);
      };

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: MaterialApp(
                initialRoute: AppRoutes.onlineMenu,
                onGenerateRoute: AppRoutes.onGenerateRoute,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('online_create_room_nav')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('online_join_room_nav')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('online_create_room_nav')));
      await tester.pumpAndSettle();

      expect(
        fakeSocket.emittedEvents.any((e) => e.$1 == 'room:create'),
        isTrue,
      );
      expect(find.byType(OnlineLobbyScreen), findsOneWidget);
      expect(find.text('RR7K2P'), findsOneWidget);
    });

    testWidgets('JoinRoomScreen validates room code and transitions to OnlineLobbyScreen',
        (tester) async {
      await accountController.signUp(
        email: 'host@royal.com',
        password: 'password123',
        username: 'host_user',
        displayName: 'Noble 1',
      );

      final joinedState = OnlinePublicState(
        roomCode: 'RR7K2P',
        roomStatus: OnlineRoomStatus.waiting,
        phase: OnlineGamePhase.lobby,
        stateVersion: 2,
        hostPlayerId: 'user_2',
        settings: const OnlineRoomSettings(),
        players: _samplePlayers(count: 2),
        roundNumber: 0,
        targetRounds: 1,
        dealerIndex: 0,
      );
      fakeSocket.onEmit = (event, payload) {
        if (event == 'room:join') {
          return OnlineActionResult(
            ok: true,
            roomCode: 'RR7K2P',
            publicState: joinedState,
          );
        }
        return const OnlineActionResult(ok: true);
      };

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: MaterialApp(
                initialRoute: AppRoutes.onlineJoinRoom,
                onGenerateRoute: AppRoutes.onGenerateRoute,
                routes: {
                  // ensure JoinRoomScreen works cleanly
                },
                home: null,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(JoinRoomScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('join_room_code_field')),
        'RR7K2P',
      );
      await tester.tap(find.byKey(const ValueKey('join_room_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byType(OnlineLobbyScreen), findsOneWidget);
      expect(find.text('RR7K2P'), findsOneWidget);
      expect(find.text('2 / 8 Players'), findsOneWidget);
    });

    testWidgets('OnlineLobbyScreen disables Start Match until 4 ready players',
        (tester) async {
      await accountController.signInWithGoogle();
      // Align host id to signed-in profile id
      final hostId = accountController.profile!.id;
      final notReadyPlayers = [
        OnlinePlayer(
          id: hostId,
          username: 'host',
          displayName: 'Host',
          avatarId: 'raja',
          seatIndex: 0,
          isHost: true,
          isReady: true,
          isConnected: true,
          totalScore: 0,
        ),
        ..._samplePlayers(count: 3, allReady: false).skip(1),
      ];

      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'RR7K2P',
          roomStatus: OnlineRoomStatus.waiting,
          phase: OnlineGamePhase.lobby,
          stateVersion: 1,
          hostPlayerId: hostId,
          settings: const OnlineRoomSettings(),
          players: notReadyPlayers,
          roundNumber: 0,
          targetRounds: 1,
          dealerIndex: 0,
        ),
      );

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: const MaterialApp(home: OnlineLobbyScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Need 1 More Player(s)'),
        findsOneWidget,
      );

      // Update to 4 ready players -> Start Online Match becomes enabled
      final allReadyPlayers = [
        OnlinePlayer(
          id: hostId,
          username: 'host',
          displayName: 'Host',
          avatarId: 'raja',
          seatIndex: 0,
          isHost: true,
          isReady: true,
          isConnected: true,
          totalScore: 0,
        ),
        for (var i = 1; i < 4; i++)
          OnlinePlayer(
            id: 'user_${i + 1}',
            username: 'p_$i',
            displayName: 'Noble ${i + 1}',
            avatarId: 'tom',
            seatIndex: i,
            isHost: false,
            isReady: true,
            isConnected: true,
            totalScore: 0,
          ),
      ];

      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'RR7K2P',
          roomStatus: OnlineRoomStatus.ready,
          phase: OnlineGamePhase.lobby,
          stateVersion: 2,
          hostPlayerId: hostId,
          settings: const OnlineRoomSettings(),
          players: allReadyPlayers,
          roundNumber: 0,
          targetRounds: 1,
          dealerIndex: 0,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Start Online Match'), findsOneWidget);
    });

    testWidgets(
        'OnlineGameplayScreen enforces turn-based guess controls and private role visibility',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await accountController.signInWithGoogle();
      final myId = accountController.profile!.id;

      final players = [
        OnlinePlayer(
          id: myId,
          username: 'me',
          displayName: 'Royal Me',
          avatarId: 'raja',
          seatIndex: 0,
          isHost: true,
          isReady: true,
          isConnected: true,
          totalScore: 0,
        ),
        for (var i = 1; i < 4; i++)
          OnlinePlayer(
            id: 'user_${i + 1}',
            username: 'p_$i',
            displayName: 'Noble ${i + 1}',
            avatarId: 'tom',
            seatIndex: i,
            isHost: false,
            isReady: true,
            isConnected: true,
            totalScore: 0,
          ),
      ];

      // 1. Not my turn (user_2 is Raja) -> Waiting banner, no accuse button
      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'RR7K2P',
          roomStatus: OnlineRoomStatus.playing,
          phase: OnlineGamePhase.rankHunt,
          stateVersion: 2,
          hostPlayerId: myId,
          settings: const OnlineRoomSettings(),
          players: players,
          roundNumber: 1,
          targetRounds: 1,
          dealerIndex: 0,
          currentSearcherPlayerId: 'user_2',
          currentSearcherRole: RoleType.raja,
          targetRole: RoleType.rani,
        ),
      );
      fakeSocket.pushPrivateState(
        OnlinePrivateState(
          roomCode: 'RR7K2P',
          playerId: myId,
          stateVersion: 2,
          roundNumber: 1,
          myRole: RoleType.thief,
          isMyTurn: false,
        ),
      );

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: const MaterialApp(home: OnlineGameplayScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your Secret Role: Thief'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('online_waiting_turn_banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('online_submit_guess_button')),
        findsNothing,
      );

      // 2. Now it IS my turn -> accuse controls appear & submitGuess emits
      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'RR7K2P',
          roomStatus: OnlineRoomStatus.playing,
          phase: OnlineGamePhase.rankHunt,
          stateVersion: 3,
          hostPlayerId: myId,
          settings: const OnlineRoomSettings(),
          players: players,
          roundNumber: 1,
          targetRounds: 1,
          dealerIndex: 0,
          currentSearcherPlayerId: myId,
          currentSearcherRole: RoleType.raja,
          targetRole: RoleType.rani,
        ),
      );
      fakeSocket.pushPrivateState(
        OnlinePrivateState(
          roomCode: 'RR7K2P',
          playerId: myId,
          stateVersion: 3,
          roundNumber: 1,
          myRole: RoleType.raja,
          isMyTurn: true,
          mustFindRole: RoleType.rani,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('online_submit_guess_button')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('online_suspect_user_2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('online_submit_guess_button')));
      await tester.pumpAndSettle();

      expect(
        fakeSocket.emittedEvents.any(
          (e) =>
              e.$1 == 'game:submitGuess' && e.$2['guessedPlayerId'] == 'user_2',
        ),
        isTrue,
      );
    });

    testWidgets(
        'OnlineGameplayScreen roleReveal uses royal card image with tap-to-reveal',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await accountController.signInWithGoogle();
      final myId = accountController.profile!.id;

      final players = [
        OnlinePlayer(
          id: myId,
          username: 'me',
          displayName: 'Royal Me',
          avatarId: 'raja',
          seatIndex: 0,
          isHost: true,
          isReady: true,
          isConnected: true,
          totalScore: 0,
        ),
        ..._samplePlayers(count: 4, allReady: true).skip(1),
      ];

      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'RR7K2P',
          roomStatus: OnlineRoomStatus.playing,
          phase: OnlineGamePhase.roleReveal,
          stateVersion: 1,
          hostPlayerId: myId,
          settings: const OnlineRoomSettings(),
          players: players,
          roundNumber: 1,
          targetRounds: 1,
          dealerIndex: 0,
          kingPlayerId: 'user_2',
        ),
      );
      fakeSocket.pushPrivateState(
        OnlinePrivateState(
          roomCode: 'RR7K2P',
          playerId: myId,
          stateVersion: 1,
          roundNumber: 1,
          myRole: RoleType.rani,
          isMyTurn: false,
        ),
      );

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: const MaterialApp(home: OnlineGameplayScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Starts face-down before tap
      expect(find.text('TAP TO REVEAL'), findsOneWidget);
      expect(find.text('Rani'), findsNothing);

      // Tap card to flip & reveal role card
      await tester.tap(find.byKey(const ValueKey('online_role_flip_card')));
      await tester.pumpAndSettle();

      expect(find.text('Rani'), findsOneWidget);
      expect(find.text('Tap the card again to hide your role'), findsOneWidget);

      // Tap card again to hide role
      await tester.tap(find.byKey(const ValueKey('online_role_flip_card')));
      await tester.pumpAndSettle();

      expect(find.text('TAP TO REVEAL'), findsOneWidget);
      expect(find.text('Rani'), findsNothing);
    });

    testWidgets(
        'OnlineLobbyScreen hides Timer and Scoring System while exposing Number of Rounds and AI Filler Bots',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await accountController.signInWithGoogle();
      final myId = accountController.profile!.id;

      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'BOT999',
          roomStatus: OnlineRoomStatus.waiting,
          phase: OnlineGamePhase.lobby,
          stateVersion: 1,
          hostPlayerId: myId,
          settings: const OnlineRoomSettings(),
          players: [
            OnlinePlayer(
              id: myId,
              username: 'host_user',
              displayName: 'Host Noble',
              avatarId: 'raja',
              seatIndex: 0,
              isHost: true,
              isReady: true,
              isConnected: true,
              totalScore: 0,
            ),
            const OnlinePlayer(
              id: 'bot_1',
              username: 'bot_palace_guardian',
              displayName: 'Palace Guardian',
              avatarId: 'senapati',
              seatIndex: 1,
              isHost: false,
              isReady: true,
              isConnected: true,
              totalScore: 0,
              isBot: true,
              botPersonality: 'cautious',
            ),
          ],
          roundNumber: 0,
          targetRounds: 1,
          dealerIndex: 0,
        ),
      );

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: const MaterialApp(home: OnlineLobbyScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Round Timer and Scoring System remain removed
      expect(find.text('Match Configuration'), findsNothing);
      expect(find.text('Round Timer'), findsNothing);
      expect(find.text('Scoring System'), findsNothing);
      expect(find.text('Default Royal Points'), findsNothing);
      expect(find.text('Custom Points'), findsNothing);
      expect(find.byKey(const ValueKey('online_scoring_default')), findsNothing);

      // Number of Rounds selector is present and updates room settings
      expect(find.byKey(const ValueKey('lobby_rounds_card')), findsOneWidget);
      expect(find.text('Number of Rounds'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('online_round_chip_3')),
      );
      await tester.tap(find.byKey(const ValueKey('online_round_chip_3')));
      await tester.pumpAndSettle();
      expect(
        fakeSocket.emittedEvents.any(
          (e) =>
              e.$1 == 'room:updateSettings' &&
              (e.$2['settings'] as Map<String, dynamic>)['targetRounds'] == 3,
        ),
        isTrue,
      );

      // Bot badge & AI Filler Bots controls are rendered without difficulty switching
      expect(find.byKey(const ValueKey('lobby_filler_bots_card')), findsOneWidget);
      expect(find.text('AI Filler Bots'), findsOneWidget);
      expect(find.text('AI'), findsOneWidget);
      expect(find.text('Bot Difficulty'), findsNothing);
      expect(
        find.byKey(const ValueKey('lobby_bot_difficulty_hard')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey('lobby_fill_to_min_bots_button')),
      );
      await tester.pumpAndSettle();
      expect(
        fakeSocket.emittedEvents.any(
          (e) => e.$1 == 'room:fillBots' && e.$2['targetCount'] == 4,
        ),
        isTrue,
      );

      await tester.tap(find.byKey(const ValueKey('lobby_add_bot_button')));
      await tester.pumpAndSettle();
      expect(
        fakeSocket.emittedEvents.any((e) => e.$1 == 'room:addBot'),
        isTrue,
      );

      await tester.tap(find.byKey(const ValueKey('lobby_remove_bot_button')));
      await tester.pumpAndSettle();
      expect(
        fakeSocket.emittedEvents.any((e) => e.$1 == 'room:removeBot'),
        isTrue,
      );
    });

    testWidgets(
        'OnlineGameplayScreen animates face-down card swap for spectators without leaking hidden roles',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await accountController.signInWithGoogle();
      final myId = accountController.profile!.id;

      final players = [
        OnlinePlayer(
          id: myId,
          username: 'me',
          displayName: 'Host Noble',
          avatarId: 'raja',
          seatIndex: 0,
          isHost: true,
          isReady: true,
          isConnected: true,
          totalScore: 0,
        ),
        const OnlinePlayer(
          id: 'bot_1',
          username: 'bot_1',
          displayName: 'Palace Guardian',
          avatarId: 'police',
          seatIndex: 1,
          isHost: false,
          isReady: true,
          isConnected: true,
          totalScore: 0,
          isBot: true,
        ),
        const OnlinePlayer(
          id: 'bot_2',
          username: 'bot_2',
          displayName: 'Royal Warrior',
          avatarId: 'soldier',
          seatIndex: 2,
          isHost: false,
          isReady: true,
          isConnected: true,
          totalScore: 0,
          isBot: true,
        ),
        const OnlinePlayer(
          id: 'bot_3',
          username: 'bot_3',
          displayName: 'Shadow Thief',
          avatarId: 'thief',
          seatIndex: 3,
          isHost: false,
          isReady: true,
          isConnected: true,
          totalScore: 0,
          isBot: true,
        ),
      ];

      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'SWP123',
          roomStatus: OnlineRoomStatus.playing,
          phase: OnlineGamePhase.guessFeedback,
          stateVersion: 2,
          hostPlayerId: myId,
          settings: const OnlineRoomSettings(),
          players: players,
          roundNumber: 1,
          targetRounds: 1,
          dealerIndex: 0,
          kingPlayerId: myId,
          latestGuess: const OnlineGuessOutcome(
            searcherPlayerId: 'bot_1',
            searcherRole: RoleType.rani,
            targetRole: RoleType.police,
            guessedPlayerId: 'bot_2',
            revealedGuessedRole: null,
            isCorrect: false,
            cardsSwapped: true,
            timedOut: false,
          ),
        ),
      );

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: const MaterialApp(home: OnlineGameplayScreen()),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('swap_spec_2_bot_1_bot_2')),
        findsOneWidget,
      );
      expect(find.text('Swapping...'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1300));
      expect(find.text('Swapped!'), findsOneWidget);
      expect(find.text('TAP TO REVEAL'), findsNothing);
    });

    testWidgets(
        'OnlineGameplayScreen matchResult displays avatars for all shared winners',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await accountController.signInWithGoogle();
      final myId = accountController.profile!.id;

      final players = _samplePlayers(count: 4, allReady: true);
      fakeSocket.pushPublicState(
        OnlinePublicState(
          roomCode: 'TIE123',
          roomStatus: OnlineRoomStatus.playing,
          phase: OnlineGamePhase.matchResult,
          stateVersion: 10,
          hostPlayerId: myId,
          settings: const OnlineRoomSettings(targetRounds: 2),
          players: players,
          roundNumber: 2,
          targetRounds: 2,
          dealerIndex: 1,
          matchResult: const OnlineMatchResult(
            winnerIds: ['user_1', 'user_4'],
            roundsPlayed: 2,
            hasSharedWinners: true,
            rankings: [
              OnlineRankedPlayer(
                rank: 1,
                playerId: 'user_1',
                displayName: 'Player 1',
                username: 'p1',
                avatarId: 'tom',
                totalScore: 1500,
                lastRoundRole: RoleType.raja,
                isWinner: true,
              ),
              OnlineRankedPlayer(
                rank: 1,
                playerId: 'user_4',
                displayName: 'Player 4',
                username: 'p4',
                avatarId: 'ben10',
                totalScore: 1500,
                lastRoundRole: RoleType.rani,
                isWinner: true,
              ),
              OnlineRankedPlayer(
                rank: 3,
                playerId: 'user_2',
                displayName: 'Player 2',
                username: 'p2',
                avatarId: 'police',
                totalScore: 600,
                lastRoundRole: RoleType.police,
                isWinner: false,
              ),
              OnlineRankedPlayer(
                rank: 4,
                playerId: 'user_3',
                displayName: 'Player 3',
                username: 'p3',
                avatarId: 'thief',
                totalScore: 200,
                lastRoundRole: RoleType.thief,
                isWinner: false,
              ),
            ],
          ),
        ),
      );

      await tester.pumpWidget(
        OnlineScope(
          controller: onlineController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: const MaterialApp(home: OnlineGameplayScreen()),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('SHARED WINNERS'), findsOneWidget);
      expect(find.text('Player 1 & Player 4'), findsOneWidget);
      expect(find.byKey(const ValueKey('podium_winner_portrait_0')), findsOneWidget);
      expect(find.byKey(const ValueKey('podium_winner_portrait_1')), findsOneWidget);
    });

    test('MultiplayerConfig resolves HTTPS production URL in release and preserves local dev defaults in debug', () {
      // Production release build always uses HTTPS Render backend (never localhost)
      expect(
        MultiplayerConfig.resolveServerUrl(
          isReleaseMode: true,
          platform: TargetPlatform.android,
        ),
        'https://raja-rani-classic-royal.onrender.com',
      );
      expect(
        MultiplayerConfig.resolveServerUrl(
          isReleaseMode: true,
          compiledUrl: 'http://localhost:4000',
          platform: TargetPlatform.android,
        ),
        'https://raja-rani-classic-royal.onrender.com',
      );
      expect(
        MultiplayerConfig.resolveServerUrl(
          isReleaseMode: true,
          overrideUrl: 'http://10.0.2.2:4000/',
          platform: TargetPlatform.android,
        ),
        'https://raja-rani-classic-royal.onrender.com',
      );
      expect(
        MultiplayerConfig.resolveServerUrl(
          isReleaseMode: true,
          compiledUrl: 'https://custom-prod.example.com/',
          platform: TargetPlatform.android,
        ),
        'https://custom-prod.example.com',
      );

      // Debug builds keep local emulator/host defaults unless configured otherwise
      expect(
        MultiplayerConfig.resolveServerUrl(
          isReleaseMode: false,
          platform: TargetPlatform.android,
        ),
        'http://10.0.2.2:4000',
      );
      expect(
        MultiplayerConfig.resolveServerUrl(
          isReleaseMode: false,
          platform: TargetPlatform.windows,
          isWeb: true,
        ),
        'http://localhost:4000',
      );
      expect(
        MultiplayerConfig.resolveServerUrl(
          isReleaseMode: false,
          platform: TargetPlatform.android,
          useProductionInDebug: true,
        ),
        'https://raja-rani-classic-royal.onrender.com',
      );
    });

    testWidgets('OnlineMenuScreen displays loading state during connect and clear error banner on failure', (tester) async {
      await accountController.signUp(
        email: 'host@royal.com',
        password: 'password123',
        username: 'host_user',
        displayName: 'Noble 1',
      );

      final failingController = OnlineController(
        socketService: fakeSocket,
        tokenProvider: () async => null,
        serverUrl: 'https://raja-rani-classic-royal.onrender.com',
      );

      await tester.pumpWidget(
        OnlineScope(
          controller: failingController,
          child: AccountScope(
            controller: accountController,
            child: GameScope(
              controller: gameController,
              child: const MaterialApp(home: OnlineMenuScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('online_create_room_nav')));
      await tester.pumpAndSettle();

      expect(
        find.text('Please log in with your account to play online.'),
        findsOneWidget,
      );
      failingController.dispose();
    });
  });
}
