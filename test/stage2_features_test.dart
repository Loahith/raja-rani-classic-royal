import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raja_rani_classic_royal/app/app.dart';
import 'package:raja_rani_classic_royal/core/constants/app_assets.dart';
import 'package:raja_rani_classic_royal/core/controllers/game_controller.dart';
import 'package:raja_rani_classic_royal/core/models/app_settings.dart';
import 'package:raja_rani_classic_royal/core/models/character_expression.dart';
import 'package:raja_rani_classic_royal/core/models/player.dart';
import 'package:raja_rani_classic_royal/core/models/role.dart';
import 'package:raja_rani_classic_royal/core/services/audio_service.dart';
import 'package:raja_rani_classic_royal/core/services/settings_storage.dart';
import 'package:raja_rani_classic_royal/features/home/home_screen.dart';
import 'package:raja_rani_classic_royal/features/how_to_play/how_to_play_screen.dart';
import 'package:raja_rani_classic_royal/features/player_setup/player_setup_screen.dart';
import 'package:raja_rani_classic_royal/features/settings/settings_screen.dart';
import 'package:raja_rani_classic_royal/shared/widgets/royal_character_portrait.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Settings persistence & audio hooks', () {
    test('SharedPreferencesSettingsStorage saves and reloads all Stage 2 settings', () async {
      SharedPreferences.setMockInitialValues({});
      const storage = SharedPreferencesSettingsStorage();

      final controller1 = GameController(
        settingsStorage: storage,
        audioService: NoopAudioService(),
      );
      await controller1.initialize();
      expect(controller1.settings.musicEnabled, isTrue);
      expect(controller1.settings.hapticsEnabled, isTrue);

      await controller1.setMusicEnabled(false);
      await controller1.setSoundEffectsEnabled(false);
      await controller1.setHapticsEnabled(false);
      await controller1.setMusicVolume(0.35);
      await controller1.setSfxVolume(0.5);

      final controller2 = GameController(
        settingsStorage: storage,
        audioService: NoopAudioService(),
      );
      await controller2.initialize();

      expect(controller2.settings.musicEnabled, isFalse);
      expect(controller2.settings.soundEffectsEnabled, isFalse);
      expect(controller2.settings.hapticsEnabled, isFalse);
      expect(controller2.settings.musicVolume, closeTo(0.35, 0.001));
      expect(controller2.settings.sfxVolume, closeTo(0.5, 0.001));
    });

    test('GameController triggers expected audio cues during round flow', () {
      final audio = NoopAudioService();
      final controller = GameController(
        settingsStorage: InMemorySettingsStorage(const AppSettings()),
        audioService: audio,
      );

      final players = const [
        Player(id: 'p1', name: 'P1', seatIndex: 0),
        Player(id: 'p2', name: 'P2', seatIndex: 1),
        Player(id: 'p3', name: 'P3', seatIndex: 2),
        Player(id: 'p4', name: 'P4', seatIndex: 3),
      ];

      controller.startMatch(players);
      expect(audio.playedEffects, contains(GameSoundEffect.chitShuffle));

      controller.beginChitPicking();
      controller.pickChit(0);
      expect(audio.playedEffects, contains(GameSoundEffect.chitSelect));

      controller.revealCurrentChit();
      expect(audio.playedEffects, contains(GameSoundEffect.cardFlip));
      expect(audio.playedEffects, contains(GameSoundEffect.roleReveal));
    });

    testWidgets('RajaRaniApp starts music on opening and retries on first pointer tap', (tester) async {
      final audio = NoopAudioService();
      final controller = GameController(
        settingsStorage: InMemorySettingsStorage(const AppSettings()),
        audioService: audio,
      );

      await tester.pumpWidget(RajaRaniApp(controller: controller));
      await tester.pump();
      expect(audio.ensureMusicCalls, greaterThanOrEqualTo(1));

      final beforeTap = audio.ensureMusicCalls;
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      expect(audio.ensureMusicCalls, greaterThan(beforeTap));
    });
  });

  group('Stage 2 screens and character portraits', () {
    testWidgets('SettingsScreen updates and persists settings', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = GameController(
        settingsStorage: const SharedPreferencesSettingsStorage(),
        audioService: NoopAudioService(),
      );
      await controller.initialize();

      await tester.pumpWidget(
        GameScope(
          controller: controller,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('settings_haptics_switch')));
      await tester.pumpAndSettle();

      expect(controller.settings.hapticsEnabled, isFalse);
    });

    testWidgets('PlayerSetupScreen supports add/remove player controls on compact screen', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final controller = GameController(
        settingsStorage: InMemorySettingsStorage(),
        audioService: NoopAudioService(),
      );

      await tester.pumpWidget(
        GameScope(
          controller: controller,
          child: const MaterialApp(home: PlayerSetupScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('4'), findsOneWidget);
      await tester.tap(find.byTooltip('Add player'));
      await tester.pumpAndSettle();
      expect(find.text('5'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove player'));
      await tester.pumpAndSettle();
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('HowToPlayScreen and RoyalCharacterPortrait render all roles without reaction badges', (tester) async {
      final controller = GameController(
        settingsStorage: InMemorySettingsStorage(),
        audioService: NoopAudioService(),
      );

      await tester.pumpWidget(
        GameScope(
          controller: controller,
          child: const MaterialApp(home: HowToPlayScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Royal Cast & Scoring Table'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Royal Cast & Scoring Table'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  for (final role in RoleType.values)
                    RoyalCharacterPortrait(
                      role: role,
                      expression: CharacterExpression.celebration,
                      showExpressionBadge: true,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RoyalCharacterPortrait), findsNWidgets(RoleType.values.length));
      expect(find.text('Celebration'), findsNothing);
      expect(find.text('Confident'), findsNothing);
    });

    testWidgets('HomeScreen switches cleanly between portrait mobile and widescreen layouts', (tester) async {
      final controller = GameController(
        settingsStorage: InMemorySettingsStorage(),
        audioService: NoopAudioService(),
      );

      // Mobile portrait viewport
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        GameScope(
          controller: controller,
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      final mobileImage = tester.widget<Image>(
        find.byKey(const ValueKey('home_front_artwork')),
      );
      expect(
        (mobileImage.image as AssetImage).assetName,
        AppAssets.homeBgPortrait,
      );

      // Desktop widescreen viewport
      tester.view.physicalSize = const Size(1280, 720);
      await tester.pump();
      final wideImage = tester.widget<Image>(
        find.byKey(const ValueKey('home_front_artwork')),
      );
      expect(
        (wideImage.image as AssetImage).assetName,
        AppAssets.homeBgWide,
      );
      expect(find.byKey(const ValueKey('home_play_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_settings_button')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('home_how_to_play_button')),
        findsOneWidget,
      );
      expect(find.text('Play Game'), findsOneWidget);
      expect(find.text('How to Play'), findsOneWidget);
    });
  });
}
