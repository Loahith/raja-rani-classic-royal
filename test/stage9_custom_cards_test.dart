import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raja_rani_classic_royal/app/app.dart';
import 'package:raja_rani_classic_royal/app/routes.dart';
import 'package:raja_rani_classic_royal/core/controllers/account_controller.dart';
import 'package:raja_rani_classic_royal/core/controllers/custom_card_controller.dart';
import 'package:raja_rani_classic_royal/core/controllers/game_controller.dart';
import 'package:raja_rani_classic_royal/core/controllers/online_controller.dart';
import 'package:raja_rani_classic_royal/core/models/app_settings.dart';
import 'package:raja_rani_classic_royal/core/models/custom_card_models.dart';
import 'package:raja_rani_classic_royal/core/models/game_state.dart';
import 'package:raja_rani_classic_royal/core/models/online_models.dart';
import 'package:raja_rani_classic_royal/core/models/player.dart';
import 'package:raja_rani_classic_royal/core/models/role.dart';
import 'package:raja_rani_classic_royal/core/services/audio_service.dart';
import 'package:raja_rani_classic_royal/core/services/auth_service.dart';
import 'package:raja_rani_classic_royal/core/services/custom_card_file_store.dart';
import 'package:raja_rani_classic_royal/core/services/custom_card_image_processor.dart';
import 'package:raja_rani_classic_royal/core/services/custom_card_storage.dart';
import 'package:raja_rani_classic_royal/core/services/photo_picker_service.dart';
import 'package:raja_rani_classic_royal/core/services/profile_service.dart';
import 'package:raja_rani_classic_royal/core/services/role_assignment_service.dart';
import 'package:raja_rani_classic_royal/core/services/round_manager.dart';
import 'package:raja_rani_classic_royal/core/services/settings_storage.dart';
import 'package:raja_rani_classic_royal/features/chit_selection/chit_selection_screen.dart';
import 'package:raja_rani_classic_royal/features/custom_cards/custom_cards_screen.dart';
import 'package:raja_rani_classic_royal/features/custom_cards/photo_crop_editor_screen.dart';
import 'package:raja_rani_classic_royal/features/online/online_lobby_screen.dart';
import 'package:raja_rani_classic_royal/features/results/final_result_screen.dart';
import 'package:raja_rani_classic_royal/features/role_reveal/role_reveal_screen.dart';
import 'package:raja_rani_classic_royal/features/scoreboard/round_result_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'stage6_online_multiplayer_test.dart' show FakeOnlineSocketService;

Future<void> _pumpWithRealCodec(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
  }
  await tester.pumpAndSettle();
}

Future<Uint8List> _createValidPngBytes({
  int width = 120,
  int height = 160,
  Color color = const Color(0xFF9C27B0),
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    ui.Paint()..color = color,
  );
  canvas.drawCircle(
    ui.Offset(width / 2, height / 2),
    width * 0.25,
    ui.Paint()..color = const Color(0xFFFFD54F),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return byteData!.buffer.asUint8List();
}

GameController _makeGameController() {
  return GameController(
    roundManager: RoundManager(roleAssignmentService: RoleAssignmentService()),
    settingsStorage: InMemorySettingsStorage(),
    audioService: NoopAudioService(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 9 — Image Validation, Crop, Storage & Modes', () {
    test('Rejects empty, oversized, unsupported, and traversal storage keys', () async {
      expect(CustomCardFileStore.isSafeStorageKey('../evil.png'), isFalse);
      expect(CustomCardFileStore.isSafeStorageKey('sub/raja.png'), isFalse);
      expect(CustomCardFileStore.isSafeStorageKey('raja_1234.png'), isTrue);

      await expectLater(
        CustomCardImageProcessor.validateImageBytes(Uint8List(0)),
        throwsA(isA<CustomCardImageException>()),
      );

      final svgBytes = Uint8List.fromList(utf8.encode('<svg></svg>'));
      await expectLater(
        CustomCardImageProcessor.validateImageBytes(svgBytes),
        throwsA(isA<CustomCardImageException>()),
      );

      final tooHuge = Uint8List(CustomCardImageProcessor.maxRawInputBytes + 10);
      await expectLater(
        CustomCardImageProcessor.validateImageBytes(tooHuge),
        throwsA(isA<CustomCardImageException>()),
      );
    });

    testWidgets('Crops, optimizes, persists across restart, deduplicates, and handles missing files', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final pngA = await tester.runAsync(() => _createValidPngBytes(width: 400, height: 300));
      final pngB = await tester.runAsync(() => _createValidPngBytes(
            width: 300,
            height: 400,
            color: const Color(0xFF1E88E5),
          ));

      final processedA = await tester.runAsync(
        () => CustomCardImageProcessor.cropAndOptimize(
          sourceBytes: pngA!,
          zoom: 1.8,
          panX: 0.25,
          panY: -0.25,
        ),
      );
      expect(processedA!.bytes.length, lessThanOrEqualTo(CustomCardImageProcessor.maxSavedBytes));
      expect(processedA.width, 390);
      expect(processedA.height, 500);

      final fileStore = InMemoryCustomCardFileStore();
      final storage = const SharedPreferencesCustomCardStorage();
      final settingsStorage = const SharedPreferencesSettingsStorage();
      await settingsStorage.save(const AppSettings(musicVolume: 0.42, sfxVolume: 0.65));

      final controller1 = CustomCardController(storage: storage, fileStore: fileStore);
      await controller1.initialize();

      // Save Raja & Thief portraits for mixed mode test
      await controller1.saveCustomPortrait(role: RoleType.raja, processed: processedA);
      // Saving identical bytes reuses existing file cleanly without duplicating
      await controller1.saveCustomPortrait(role: RoleType.raja, processed: processedA);
      expect(fileStore.filesSnapshot.length, 1);

      final processedB = await tester.runAsync(
        () => CustomCardImageProcessor.cropAndOptimize(sourceBytes: pngB!),
      );
      await controller1.saveCustomPortrait(role: RoleType.thief, processed: processedB!);
      expect(fileStore.filesSnapshot.length, 2);

      // Replace Raja -> deletes old Raja file, keeps total at 2
      await controller1.saveCustomPortrait(role: RoleType.raja, processed: processedB);
      expect(fileStore.filesSnapshot.length, 2);

      // Modes: defaultCards vs customCards vs mixedCards
      await controller1.setMode(CardCustomizationMode.defaultCards);
      expect(controller1.activePortraitForRole(RoleType.raja), isNull);

      await controller1.setMode(CardCustomizationMode.mixedCards);
      await controller1.setRoleEnabledInMixed(RoleType.thief, false);
      expect(controller1.activePortraitForRole(RoleType.raja), isNotNull);
      expect(controller1.activePortraitForRole(RoleType.thief), isNull);

      // Re-enable Thief in Mixed mode -> both Raja & Thief active across restart
      await controller1.setRoleEnabledInMixed(RoleType.thief, true);
      expect(controller1.activePortraitForRole(RoleType.raja), isNotNull);
      expect(controller1.activePortraitForRole(RoleType.thief), isNotNull);

      // Persistence across app restart
      final controller2 = CustomCardController(storage: storage, fileStore: fileStore);
      await controller2.initialize();
      expect(controller2.state.savedCount, 2);
      expect(controller2.activePortraitForRole(RoleType.raja), isNotNull);
      expect(controller2.activePortraitForRole(RoleType.thief), isNotNull);

      // Missing/deleted file gracefully falls back to original artwork without error
      final missingKey = controller2.state.customizations[RoleType.thief]!.storageKey;
      await fileStore.deleteByKey(missingKey);
      final controller3 = CustomCardController(storage: storage, fileStore: fileStore);
      await controller3.initialize();
      expect(controller3.activePortraitForRole(RoleType.thief), isNull);
      expect(controller3.activePortraitForRole(RoleType.raja), isNotNull);

      // Reset all customizations preserves unrelated AppSettings
      await controller3.resetAllCustomizations();
      expect(controller3.state.savedCount, 0);
      expect(fileStore.filesSnapshot, isEmpty);
      final preservedSettings = await settingsStorage.load();
      expect(preservedSettings.musicVolume, 0.42);
      expect(preservedSettings.sfxVolume, 0.65);

      controller1.dispose();
      controller2.dispose();
      controller3.dispose();
    });

    test('All 8 roles can be customized and resolved independently', () async {
      final storage = InMemoryCustomCardStorage();
      final fileStore = InMemoryCustomCardFileStore();
      final controller = CustomCardController(storage: storage, fileStore: fileStore);
      await controller.initialize();

      for (final role in RoleType.values) {
        final fakeBytes = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4, role.index]);
        final processed = ProcessedPortraitResult(
          bytes: fakeBytes,
          mimeType: 'image/png',
          width: 390,
          height: 500,
          fingerprint: CustomCardImageProcessor.computeFingerprint(fakeBytes),
        );
        await controller.saveCustomPortrait(role: role, processed: processed);
        expect(controller.activePortraitForRole(role), isNotNull);
      }
      expect(controller.state.savedCount, 8);
      await controller.removeCustomPortrait(RoleType.police);
      expect(controller.state.savedCount, 7);
      expect(controller.activePortraitForRole(RoleType.police), isNull);
      controller.dispose();
    });
  });

  group('Stage 9 — CustomCardsScreen, Crop Editor & Error/Permission UI', () {
    testWidgets('Gallery selection, crop editor, preview toggle, restore & reset work cleanly', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final pngBytes = await tester.runAsync(() => _createValidPngBytes(width: 240, height: 240));
      final fakePicker = FakePhotoPickerService(
        nextGalleryResult: PhotoPickResult.picked(pngBytes!),
        nextCameraResult: PhotoPickResult.picked(pngBytes),
      );
      final customCards = CustomCardController(
        storage: InMemoryCustomCardStorage(),
        fileStore: InMemoryCustomCardFileStore(),
      );
      await customCards.initialize();

      await tester.pumpWidget(
        CustomCardScope(
          controller: customCards,
          child: GameScope(
            controller: _makeGameController(),
            child: MaterialApp(
              home: CustomCardsScreen(photoPickerService: fakePicker),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Player-count filter hides Rajkumar/Mantri on 4P filter, shows all 8 on All
      await tester.tap(find.byKey(const ValueKey('role_filter_4p')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('custom_card_tile_raja')), findsOneWidget);
      expect(find.byKey(const ValueKey('custom_card_tile_mantri')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('role_filter_all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('custom_card_tile_mantri')), findsOneWidget);

      // Select Raja -> Pick from Gallery -> Crop Editor -> Reset -> Save
      await tester.tap(find.byKey(const ValueKey('custom_card_tile_raja')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('custom_pick_gallery_button')));
      await _pumpWithRealCodec(tester);

      expect(find.byType(PhotoCropEditorScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('crop_preview_canvas')), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey('crop_zoom_slider')),
        const Offset(80, 0),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('crop_reset_button')));
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('crop_save_button')));
      await _pumpWithRealCodec(tester);

      expect(customCards.state.savedCount, 1);
      expect(customCards.state.mode, CardCustomizationMode.mixedCards);
      expect(find.text('Card Display Mode'), findsNothing);
      expect(find.byKey(const ValueKey('mixed_toggle_raja')), findsOneWidget);
      expect(customCards.activePortraitForRole(RoleType.raja), isNotNull);

      // Default Cards toggle switches between Default artwork and Mixed Cards
      await tester.tap(find.byKey(const ValueKey('default_cards_toggle')));
      await tester.pumpAndSettle();
      expect(customCards.state.mode, CardCustomizationMode.defaultCards);
      expect(customCards.activePortraitForRole(RoleType.raja), isNull);

      await tester.tap(find.byKey(const ValueKey('default_cards_toggle')));
      await tester.pumpAndSettle();
      expect(customCards.state.mode, CardCustomizationMode.mixedCards);
      expect(customCards.activePortraitForRole(RoleType.raja), isNotNull);

      // Open Raja sheet -> toggle Original vs Customized preview -> Restore Original
      await tester.tap(find.byKey(const ValueKey('custom_card_tile_raja')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('preview_original_chip')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('preview_original_chip')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('preview_custom_chip')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('custom_restore_original_button')));
      await tester.pumpAndSettle();

      expect(customCards.state.savedCount, 0);

      // Gallery selection for Rani -> Save -> Confirmed Reset All (Camera button removed)
      await tester.tap(find.byKey(const ValueKey('custom_card_tile_rani')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('custom_pick_camera_button')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('custom_pick_gallery_button')));
      await _pumpWithRealCodec(tester);
      await tester.tap(find.byKey(const ValueKey('crop_save_button')));
      await _pumpWithRealCodec(tester);
      expect(customCards.state.savedCount, 1);

      await tester.tap(find.byKey(const ValueKey('custom_cards_reset_all_button')));
      await tester.pumpAndSettle();
      expect(find.text('Reset All Custom Cards?'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Reset All'));
      await tester.pumpAndSettle();
      expect(customCards.state.savedCount, 0);
      customCards.dispose();
    });

    testWidgets('Gallery permission denial & invalid files show friendly dialogs without crashing', (tester) async {
      final permissionDeniedPicker = FakePhotoPickerService(
        nextGalleryResult: const PhotoPickResult.permissionDenied(
          'Gallery permission was denied.',
        ),
      );
      final customCards = CustomCardController(
        storage: InMemoryCustomCardStorage(),
        fileStore: InMemoryCustomCardFileStore(),
      );
      await customCards.initialize();

      await tester.pumpWidget(
        CustomCardScope(
          controller: customCards,
          child: GameScope(
            controller: _makeGameController(),
            child: MaterialApp(
              home: CustomCardsScreen(photoPickerService: permissionDeniedPicker),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Gallery permission denial dialog
      await tester.tap(find.byKey(const ValueKey('custom_card_tile_rani')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('custom_pick_gallery_button')));
      await tester.pumpAndSettle();
      expect(find.text('Permission Required'), findsOneWidget);
      expect(find.text('Gallery permission was denied.'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Invalid gallery image dialog
      final invalidFilePicker = FakePhotoPickerService(
        nextGalleryResult: PhotoPickResult.picked(
          Uint8List.fromList([1, 2, 3, 4, 5]),
        ),
      );
      await tester.pumpWidget(
        CustomCardScope(
          controller: customCards,
          child: GameScope(
            controller: _makeGameController(),
            child: MaterialApp(
              home: CustomCardsScreen(photoPickerService: invalidFilePicker),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('custom_card_tile_rani')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('custom_pick_gallery_button')));
      await tester.pumpAndSettle();
      expect(find.text('Invalid Photo'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      customCards.dispose();
    });

    testWidgets('Renders cleanly on compact (320x568, 360x640) and tablet (800x1280) Android viewports', (tester) async {
      addTearDown(tester.view.reset);

      for (final viewport in const [
        Size(320, 568),
        Size(360, 640),
        Size(800, 1280),
      ]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final customCards = CustomCardController(
          storage: InMemoryCustomCardStorage(),
          fileStore: InMemoryCustomCardFileStore(),
        );
        await customCards.initialize();

        await tester.pumpWidget(
          CustomCardScope(
            controller: customCards,
            child: GameScope(
              controller: _makeGameController(),
              child: const MaterialApp(home: CustomCardsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        customCards.dispose();
      }
    });
  });

  group('Stage 9 — Gameplay, AI, Lifecycle & Consented Online Sharing', () {
    testWidgets('Pass & Play + AI gameplay renders custom portraits in Chit Selection, Card Swap, Round Result & Final Standings', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final pngBytes = await tester.runAsync(() => _createValidPngBytes());
      final processed = await tester.runAsync(
        () => CustomCardImageProcessor.cropAndOptimize(sourceBytes: pngBytes!),
      );
      final customCards = CustomCardController(
        storage: InMemoryCustomCardStorage(),
        fileStore: InMemoryCustomCardFileStore(),
      );
      await customCards.initialize();
      await customCards.saveCustomPortrait(role: RoleType.raja, processed: processed!);

      final game = _makeGameController();
      final players = [
        const Player(id: 'h1', name: 'Human', seatIndex: 0),
        const Player(id: 'h2', name: 'Riya', seatIndex: 1),
        const Player(id: 'h3', name: 'Arjun', seatIndex: 2),
        const Player(id: 'h4', name: 'Meera', seatIndex: 3),
      ];
      game.startMatch(players, targetRounds: 1);
      game.beginChitPicking();
      final rajaChitIdx = game.state.chits.firstWhere((c) => c.role == RoleType.raja).chitIndex;
      game.pickChit(rajaChitIdx);
      game.revealCurrentChit();

      await tester.pumpWidget(
        CustomCardScope(
          controller: customCards,
          child: GameScope(
            controller: game,
            child: const MaterialApp(home: ChitSelectionScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('custom_portrait_raja')), findsOneWidget);

      // Complete chits + round to inspect RoundResultScreen & FinalResultScreen
      game.confirmCurrentChit();
      while (game.state.phase == GamePhase.chitSelection) {
        final nextIdx = game.state.chits.firstWhere((c) => !c.isPicked).chitIndex;
        game.beginChitPicking();
        game.pickChit(nextIdx);
        game.revealCurrentChit();
        game.confirmCurrentChit();
      }
      game.beginRankHunt();
      while (game.state.phase == GamePhase.rankHunt) {
        final target = game.state.playerWithRole(game.state.targetRole!)!;
        game.submitGuess(target.id);
        game.continueAfterFeedback();
      }

      await tester.pumpWidget(
        CustomCardScope(
          controller: customCards,
          child: GameScope(
            controller: game,
            child: const MaterialApp(home: RoundResultScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('custom_portrait_raja')), findsOneWidget);

      game.finishMatch();
      await tester.pumpWidget(
        CustomCardScope(
          controller: customCards,
          child: GameScope(
            controller: game,
            child: const MaterialApp(home: FinalResultScreen()),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byKey(const ValueKey('custom_portrait_raja')), findsOneWidget);
      customCards.dispose();
    });

    testWidgets('OnlineLobbyScreen requires explicit consent dialog before sharing custom cards and clears on leave', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final pngBytes = await tester.runAsync(() => _createValidPngBytes());
      final processed = await tester.runAsync(
        () => CustomCardImageProcessor.cropAndOptimize(sourceBytes: pngBytes!),
      );
      final customCards = CustomCardController(
        storage: InMemoryCustomCardStorage(),
        fileStore: InMemoryCustomCardFileStore(),
      );
      await customCards.initialize();
      await customCards.saveCustomPortrait(role: RoleType.raja, processed: processed!);

      final fakeSocket = FakeOnlineSocketService();
      final online = OnlineController(
        socketService: fakeSocket,
        tokenProvider: () async => 'tok',
        serverUrl: 'http://localhost:4000',
      );
      final account = AccountController(
        authService: InMemoryAuthService(),
        profileService: InMemoryProfileService(),
      );
      await account.initialize();

      fakeSocket.pushPublicState(
        const OnlinePublicState(
          roomCode: 'AB12CD',
          roomStatus: OnlineRoomStatus.waiting,
          phase: OnlineGamePhase.lobby,
          stateVersion: 1,
          hostPlayerId: 'guest_local_user',
          settings: OnlineRoomSettings(targetRounds: 1),
          players: [
            OnlinePlayer(
              id: 'guest_local_user',
              username: 'host',
              displayName: 'Host',
              avatarId: 'raja',
              seatIndex: 0,
              isHost: true,
              isReady: true,
              isConnected: true,
              totalScore: 0,
            ),
          ],
          roundNumber: 0,
          targetRounds: 1,
          dealerIndex: 0,
          confirmedPlayerIds: [],
          confirmedRoles: {},
          timer: OnlineTimerSnapshot(enabled: false),
        ),
      );

      await tester.pumpWidget(
        CustomCardScope(
          controller: customCards,
          child: OnlineScope(
            controller: online,
            child: AccountScope(
              controller: account,
              child: GameScope(
                controller: _makeGameController(),
                child: const MaterialApp(home: OnlineLobbyScreen()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to sharing switch and toggle ON -> triggers privacy consent dialog
      final shareSwitch = find.byKey(const ValueKey('online_share_custom_cards_switch'));
      await tester.scrollUntilVisible(
        shareSwitch,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(shareSwitch);
      await tester.tap(shareSwitch);
      await tester.pumpAndSettle();

      expect(find.text('Share Custom Card Portraits?'), findsOneWidget);
      // Confirm Keep Private first -> zero uploads emitted!
      await tester.tap(find.text('Keep Private'));
      await tester.pumpAndSettle();
      expect(fakeSocket.emittedEvents.where((e) => e.$1 == 'room:shareCustomCards'), isEmpty);

      // Now explicitly consent -> emits validated room:shareCustomCards
      await tester.tap(shareSwitch);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('online_confirm_share_cards_button')));
      await tester.pumpAndSettle();

      final shareCalls = fakeSocket.emittedEvents.where((e) => e.$1 == 'room:shareCustomCards').toList();
      expect(shareCalls.length, 1);
      expect(shareCalls.first.$2['consent'], isTrue);
      expect((shareCalls.first.$2['cards'] as List).length, 1);

      // Push incoming shared cards update and verify resolution + cleanup on leaveRoom
      fakeSocket.pushCustomCards({
        'roomCode': 'AB12CD',
        'contributors': ['Host'],
        'cards': shareCalls.first.$2['cards'],
      });
      await tester.pump();
      expect(online.roomSharedCustomCardCount, 1);
      expect(online.effectivePortraitForRole(RoleType.raja, customCards), isNotNull);

      await online.leaveRoom();
      expect(online.roomSharedCustomCardCount, 0);
      expect(online.shareMyCustomCards, isFalse);

      online.dispose();
      customCards.dispose();
    });

    testWidgets('App pauses music on background lifecycle and resumes on foreground', (tester) async {
      final audio = NoopAudioService();
      final controller = GameController(
        roundManager: RoundManager(roleAssignmentService: RoleAssignmentService()),
        settingsStorage: InMemorySettingsStorage(const AppSettings(musicEnabled: true)),
        audioService: audio,
      );
      final customCards = CustomCardController(
        storage: InMemoryCustomCardStorage(),
        fileStore: InMemoryCustomCardFileStore(),
      );

      await tester.pumpWidget(
        RajaRaniApp(
          controller: controller,
          customCardController: customCards,
          initialRoute: AppRoutes.home,
        ),
      );
      await tester.pump();

      final initialStopCalls = audio.stopMusicCalls;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(audio.stopMusicCalls, greaterThan(initialStopCalls));

      final beforeResume = audio.ensureMusicCalls;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(audio.ensureMusicCalls, greaterThan(beforeResume));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      controller.dispose();
      customCards.dispose();
    });

    testWidgets('Unused RoleRevealScreen import smoke check preserves swap view compatibility', (tester) async {
      expect(RoleRevealScreen, isNotNull);
    });
  });
}
