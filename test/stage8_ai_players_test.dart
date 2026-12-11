import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raja_rani_classic_royal/app/app.dart';
import 'package:raja_rani_classic_royal/core/ai/bot_decision_service.dart';
import 'package:raja_rani_classic_royal/core/ai/bot_memory_service.dart';
import 'package:raja_rani_classic_royal/core/ai/bot_turn_controller.dart';
import 'package:raja_rani_classic_royal/core/constants/game_constants.dart';
import 'package:raja_rani_classic_royal/core/controllers/game_controller.dart';
import 'package:raja_rani_classic_royal/core/models/bot_models.dart';
import 'package:raja_rani_classic_royal/core/models/game_state.dart';
import 'package:raja_rani_classic_royal/core/models/player.dart';
import 'package:raja_rani_classic_royal/core/models/role.dart';
import 'package:raja_rani_classic_royal/core/services/audio_service.dart';
import 'package:raja_rani_classic_royal/core/services/dealer_turn_service.dart';
import 'package:raja_rani_classic_royal/core/services/role_assignment_service.dart';
import 'package:raja_rani_classic_royal/core/services/round_manager.dart';
import 'package:raja_rani_classic_royal/core/services/settings_storage.dart';
import 'package:raja_rani_classic_royal/features/chit_selection/chit_selection_screen.dart';
import 'package:raja_rani_classic_royal/features/interrogation/interrogation_screen.dart';
import 'package:raja_rani_classic_royal/features/results/final_result_screen.dart';
import 'package:raja_rani_classic_royal/features/role_reveal/role_reveal_screen.dart';
import 'package:raja_rani_classic_royal/shared/widgets/royal_chit_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameController _createTestController({
  int seed = 42,
}) {
  return GameController(
    roundManager: RoundManager(
      roleAssignmentService: RoleAssignmentService(random: Random(seed)),
    ),
    settingsStorage: InMemorySettingsStorage(),
    audioService: NoopAudioService(),
    botDecisionService: BotDecisionService(random: Random(seed)),
  );
}

void main() {
  group('Stage 8 — Bot Filling & Settings Persistence', () {
    const dealerService = DealerAndTurnService();

    test('Supports valid human + bot mixtures (1+3, 2+2, 3+5, 4+4) and enforces 4-8 limits', () {
      final oneHuman = dealerService.buildMixedPlayers(
        totalPlayers: 4,
        humanCount: 1,
        rawHumanNames: ['Loahith'],
        botDifficulty: BotDifficulty.hard,
      );
      expect(oneHuman.isValid, isTrue);
      expect(oneHuman.players.length, 4);
      expect(oneHuman.players.where((p) => !p.isBot).length, 1);
      expect(oneHuman.players.where((p) => p.isBot).length, 3);

      final twoHumans = dealerService.buildMixedPlayers(
        totalPlayers: 4,
        humanCount: 2,
        rawHumanNames: ['Aarav', 'Meera'],
      );
      expect(twoHumans.isValid, isTrue);
      expect(twoHumans.players.where((p) => !p.isBot).length, 2);
      expect(twoHumans.players.where((p) => p.isBot).length, 2);

      final threeAndFive = dealerService.buildMixedPlayers(
        totalPlayers: 8,
        humanCount: 3,
        rawHumanNames: ['P1', 'P2', 'P3'],
      );
      expect(threeAndFive.isValid, isTrue);
      expect(threeAndFive.players.length, 8);
      expect(threeAndFive.players.where((p) => p.isBot).length, 5);

      final fourAndFour = dealerService.buildMixedPlayers(
        totalPlayers: 8,
        humanCount: 4,
        rawHumanNames: ['H1', 'H2', 'H3', 'H4'],
      );
      expect(fourAndFour.isValid, isTrue);
      expect(fourAndFour.players.length, 8);
      final uniqueNames = fourAndFour.players.map((p) => p.name.toLowerCase()).toSet();
      expect(uniqueNames.length, 8);

      // Invalid counts rejected cleanly.
      final tooFew = dealerService.buildMixedPlayers(
        totalPlayers: 3,
        humanCount: 1,
        rawHumanNames: ['H1'],
      );
      expect(tooFew.isValid, isFalse);

      final tooMany = dealerService.buildMixedPlayers(
        totalPlayers: 9,
        humanCount: 4,
        rawHumanNames: ['H1', 'H2', 'H3', 'H4'],
      );
      expect(tooMany.isValid, isFalse);
    });

    test('Avoids duplicate bot names even when a human uses a catalog bot name', () {
      final result = dealerService.buildMixedPlayers(
        totalPlayers: 4,
        humanCount: 1,
        rawHumanNames: ['Royal Warrior'],
      );
      expect(result.isValid, isTrue);
      final names = result.players.map((p) => p.name.toLowerCase()).toSet();
      expect(names.length, 4);
    });

    test('SharedPreferencesSettingsStorage persists personality mode and timer', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = GameController(
        settingsStorage: const SharedPreferencesSettingsStorage(),
        audioService: NoopAudioService(),
      );
      await controller.initialize();
      expect(controller.settings.autoBotPersonalities, isTrue);
      expect(controller.settings.defaultTurnTimerSeconds, isNull);

      await controller.setAutoBotPersonalities(false);
      await controller.setDefaultTurnTimerSeconds(60);

      final reloaded = GameController(
        settingsStorage: const SharedPreferencesSettingsStorage(),
        audioService: NoopAudioService(),
      );
      await reloaded.initialize();
      expect(reloaded.settings.autoBotPersonalities, isFalse);
      expect(reloaded.settings.defaultTurnTimerSeconds, 60);
    });
  });

  group('Stage 8 — AI Privacy, Deduction, Difficulties & Roles', () {
    const memoryService = BotMemoryService();

    test('Bots NEVER read or depend on hidden human roles', () {
      const players = [
        Player(id: 'h1', name: 'Human 1', seatIndex: 0),
        Player(id: 'h2', name: 'Human 2', seatIndex: 1),
        Player(id: 'h3', name: 'Human 3', seatIndex: 2),
        Player(
          id: 'b1',
          name: 'Royal Detective',
          seatIndex: 3,
          isBot: true,
          botProfile: BotProfile(
            difficulty: BotDifficulty.hard,
            personality: BotPersonality.analytical,
          ),
        ),
      ];

      final stateA = GameState(
        players: players,
        roundNumber: 1,
        targetRounds: 1,
        phase: GamePhase.rankHunt,
        assignments: const {
          'b1': RoleType.raja,
          'h1': RoleType.rani,
          'h2': RoleType.police,
          'h3': RoleType.thief,
        },
        currentSearcherPlayerId: 'b1',
        currentSearcherRole: RoleType.raja,
        targetRole: RoleType.rani,
      );

      // Permute the humans' hidden roles completely!
      final stateB = stateA.copyWith(
        assignments: const {
          'b1': RoleType.raja,
          'h1': RoleType.thief,
          'h2': RoleType.rani,
          'h3': RoleType.police,
        },
      );

      final viewA = memoryService.buildKnowledgeView(
        state: stateA,
        botPlayer: players.last,
      );
      final viewB = memoryService.buildKnowledgeView(
        state: stateB,
        botPlayer: players.last,
      );

      expect(viewA.ownRole, viewB.ownRole);
      expect(viewA.confirmedRoles, viewB.confirmedRoles);
      expect(viewA.eligibleTargets, viewB.eligibleTargets);

      final decA = BotDecisionService(random: Random(7)).decideFromKnowledge(viewA);
      final decB = BotDecisionService(random: Random(7)).decideFromKnowledge(viewB);
      expect(decA.targetPlayerId, decB.targetPlayerId);
      expect(decA.reasoningTag, decB.reasoningTag);
    });

    test('Hard AI deduces swapped roles from public guesses across rounds without cheating', () {
      // Simulation: 4 players.
      // Previously, Player h1 searched as Raja and wrongly guessed h2.
      // Cards swapped -> h2 now publicly holds Raja, wait — suppose b1 had Police,
      // and earlier Rani (h1) swapped with h2 who previously failed Police/Rani check,
      // or b1 was guessed while holding Police -> b1 handed Police to h1!
      final players = const [
        Player(id: 'h1', name: 'Human 1', seatIndex: 0),
        Player(id: 'h2', name: 'Human 2', seatIndex: 1),
        Player(id: 'h3', name: 'Human 3', seatIndex: 2),
        Player(
          id: 'b1',
          name: 'Analytical Bot',
          seatIndex: 3,
          isBot: true,
          botProfile: BotProfile(
            difficulty: BotDifficulty.hard,
            personality: BotPersonality.analytical,
          ),
        ),
      ];

      final roundManager = RoundManager();
      var state = GameState(
        players: players,
        roundNumber: 1,
        targetRounds: 1,
        phase: GamePhase.rankHunt,
        assignments: const {
          'h1': RoleType.raja,
          'b1': RoleType.rani,
          'h2': RoleType.police,
          'h3': RoleType.thief,
        },
        currentSearcherPlayerId: 'h1',
        currentSearcherRole: RoleType.raja,
        targetRole: RoleType.rani,
      );

      // h1 (Raja) guesses h3 wrongly -> h1 and h3 swap -> h3 now holds Raja, h1 holds Thief.
      state = roundManager.submitGuess(state, 'h3');
      state = roundManager.continueAfterFeedback(state);
      expect(state.currentSearcherPlayerId, 'h3');
      expect(state.currentSearcherRole, RoleType.raja);

      // h3 (now Raja) guesses b1 (Rani) correctly! Now b1 (Rani) must find Police!
      state = roundManager.submitGuess(state, 'b1');
      state = roundManager.continueAfterFeedback(state);
      expect(state.currentSearcherPlayerId, 'b1');
      expect(state.targetRole, RoleType.police);

      // Publicly: h3 was Raja (confirmed). h1 was the first Raja who wrongly guessed h3,
      // meaning BEFORE the swap h3 was NOT Rani — wait: after h1->h3 swap, h1 got h3's card
      // which was NOT Rani! Can h1 be Thief or Police? Wait: when h1 guessed h3, targetRole was Rani,
      // so h3 was NOT Rani, NOT Raja -> h3 could be Police or Thief. If instead earlier Raja guessed h2:
      final view = memoryService.buildKnowledgeView(state: state, botPlayer: players[3]);
      final mem = memoryService.analyze(view);
      // h3 is confirmed as Raja, b1 is Rani -> neither h3 nor b1 is in eligibleTargets.
      expect(view.eligibleTargets.map((p) => p.id), containsAll(['h1', 'h2']));
      expect(mem.knownRoleOf('h3'), RoleType.raja);

      // Now simulate an earlier guess where b1 WAS wrongly accused of Rani while holding Thief,
      // then b1 got Raja: b1 legally knows the accuser now holds Thief!
      final stateDirectSwap = GameState(
        players: players,
        roundNumber: 1,
        targetRounds: 1,
        phase: GamePhase.rankHunt,
        assignments: const {
          'h1': RoleType.raja,
          'b1': RoleType.police,
          'h2': RoleType.rani,
          'h3': RoleType.thief,
        },
        currentSearcherPlayerId: 'h1',
        currentSearcherRole: RoleType.raja,
        targetRole: RoleType.rani,
      );
      // h1 (Raja) guesses b1 (Police) wrongly! b1 receives Raja and knows h1 received Police!
      var swapState = roundManager.submitGuess(stateDirectSwap, 'b1');
      swapState = roundManager.continueAfterFeedback(swapState);
      // b1 (now Raja) guesses h2 (Rani) correctly.
      swapState = roundManager.submitGuess(swapState, 'h2');
      swapState = roundManager.continueAfterFeedback(swapState);
      // h2 (Rani) guesses h1 (Police) correctly.
      swapState = roundManager.submitGuess(swapState, 'h1');
      swapState = roundManager.continueAfterFeedback(swapState);
      // Now h1 (Police) catches h3! Or test when b1 itself searches for Police knowing it handed Police to h1:
      // Let's check Hard AI immediately after swap knows h1 holds Police (NOT Rani)!
      final b1AsRajaState = GameState(
        players: players,
        roundNumber: 1,
        targetRounds: 1,
        phase: GamePhase.rankHunt,
        assignments: swapState.assignments,
        confirmedPlayerIds: const {},
        guessHistory: [swapState.guessHistory.first],
        currentSearcherPlayerId: 'b1',
        currentSearcherRole: RoleType.raja,
        targetRole: RoleType.rani,
      );
      final b1View = memoryService.buildKnowledgeView(
        state: b1AsRajaState,
        botPlayer: players[3],
      );
      final b1Memory = memoryService.analyze(b1View);
      expect(b1Memory.knownRoleOf('h1'), RoleType.police);

      final decision = BotDecisionService(random: Random(1)).decideFromKnowledge(b1View);
      // Hard Analytical bot never accuses h1 for Rani when it literally handed Police to h1!
      expect(decision.targetPlayerId, isNot('h1'));
    });

    test('Complete matches play through 4-8 players, all 3 difficulties, all 8 roles, swaps, and rematch', () {
      for (final difficulty in BotDifficulty.values) {
        for (final totalPlayers in [4, 5, 6, 7, 8]) {
          final controller = _createTestController(
            seed: totalPlayers * 17 + difficulty.index,
          );
          final humanCount = totalPlayers == 4 ? 1 : (totalPlayers == 8 ? 3 : 2);
          final setup = controller.buildMixedPlayers(
            totalPlayers: totalPlayers,
            humanCount: humanCount,
            rawHumanNames: List.generate(humanCount, (i) => 'Human ${i + 1}'),
            botDifficulty: difficulty,
            autoBotPersonalities: false,
            customBotPersonalities: BotPersonality.values,
          );
          expect(setup.isValid, isTrue);
          controller.startMatch(setup.players, targetRounds: 2, turnTimerSeconds: 60);

          // Play both rounds completely using real controller methods.
          for (var round = 1; round <= 2; round++) {
            expect(controller.state.phase, GamePhase.chitSelection);
            while (controller.state.phase == GamePhase.chitSelection) {
              final picker = controller.state.currentPicker!;
              if (picker.isBot) {
                expect(controller.performBotChitTurn(), isNotNull);
              } else {
                if (controller.state.chitTurnStage ==
                    ChitTurnStage.awaitingPrivacyHandoff) {
                  controller.beginChitPicking();
                }
                final unpicked =
                    controller.state.chits.firstWhere((c) => !c.isPicked);
                controller.pickChit(unpicked.chitIndex);
                controller.revealCurrentChit();
                controller.confirmCurrentChit();
              }
            }

            expect(controller.state.phase, GamePhase.kingReveal);
            final expectedRoles = GameConstants.rolesByPlayerCount[totalPlayers]!;
            expect(controller.state.assignments.values.toSet(), expectedRoles.toSet());

            controller.beginRankHunt();
            var safetySteps = 0;
            while (controller.state.phase == GamePhase.rankHunt && safetySteps < 150) {
              safetySteps++;
              final searcher = controller.state.currentSearcherPlayer!;
              if (searcher.isBot && safetySteps < 40) {
                final decision = controller.executeBotGuessTurn();
                expect(decision, isNotNull);
                expect(decision!.targetPlayerId, isNot(searcher.id));
              } else {
                // Human picks rotating candidates first to exercise swaps, then resolves chain cleanly.
                final targets = controller.eligibleTargets();
                expect(targets, isNotEmpty);
                final targetRole = controller.state.targetRole!;
                final targetId = safetySteps >= 25
                    ? controller.state.playerWithRole(targetRole)!.id
                    : targets[safetySteps % targets.length].id;
                controller.submitGuess(targetId);
              }
              expect(controller.state.phase, GamePhase.guessFeedback);
              controller.continueAfterFeedback();
            }

            expect(controller.state.phase, GamePhase.roundResult);
            expect(controller.state.latestRoundSummary, isNotNull);
            if (round < 2) {
              controller.startNextRound();
            }
          }

          controller.finishMatch();
          expect(controller.state.phase, GamePhase.matchResult);
          final result = controller.buildMatchResult();
          expect(result.rankings.length, totalPlayers);
          expect(result.roundsPlayed, 2);

          // Rematch preserves bots + humans + settings cleanly.
          controller.playAgainWithSamePlayers();
          expect(controller.state.roundNumber, 1);
          expect(controller.state.players.length, totalPlayers);
          expect(controller.state.turnTimerSeconds, 60);
          expect(controller.state.players.every((p) => p.totalScore == 0), isTrue);

          controller.dispose();
        }
      }
    });

    test('BotTurnController prevents duplicate scheduling and concurrent execution', () async {
      final turnController = BotTurnController();
      var executionCount = 0;

      turnController.scheduleTurn(
        turnKey: 'turn_1',
        delay: const Duration(milliseconds: 20),
        action: () async {
          executionCount++;
        },
      );
      // Duplicate call with same turnKey must be ignored!
      turnController.scheduleTurn(
        turnKey: 'turn_1',
        delay: const Duration(milliseconds: 20),
        action: () async {
          executionCount++;
        },
      );

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(executionCount, 1);
      turnController.dispose();
    });
  });

  group('Stage 8 — AI UI Integration & Privacy Tests', () {
    testWidgets('PlayerSetupScreen configures Play with AI & Custom Match cleanly', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final controller = _createTestController();
      await tester.pumpWidget(RajaRaniApp(controller: controller));
      await tester.tap(find.byKey(const ValueKey('home_play_button')));
      await tester.pumpAndSettle();

      // Switch to Play with AI (1 Human + 3 AI Bots)
      await tester.tap(find.byKey(const ValueKey('mode_chip_aiOnly')));
      await tester.pumpAndSettle();
      expect(find.text('1 Human + 3 AI Bots'), findsOneWidget);

      // Ensure removed difficulty, timer, match length, and personality options stay hidden
      expect(find.byKey(const ValueKey('ai_settings_card')), findsNothing);
      expect(find.byKey(const ValueKey('difficulty_chip_hard')), findsNothing);
      expect(find.byKey(const ValueKey('turn_timer_card')), findsNothing);
      expect(find.byKey(const ValueKey('match_length_card')), findsNothing);
      expect(find.byKey(const ValueKey('personality_mode_auto')), findsNothing);

      // Switch to Custom Match -> 2 Humans + 2 AI Bots
      await tester.ensureVisible(find.byKey(const ValueKey('mode_chip_custom')));
      await tester.tap(find.byKey(const ValueKey('mode_chip_custom')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('human_count_chip_2')));
      await tester.tap(find.byKey(const ValueKey('human_count_chip_2')));
      await tester.pumpAndSettle();
      expect(find.text('2 Humans + 2 AI Bots'), findsOneWidget);

      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      expect(find.byType(ChitSelectionScreen), findsOneWidget);
      expect(controller.state.humanPlayerCount, 2);
      expect(controller.state.botPlayerCount, 2);
      expect(controller.state.turnTimerSeconds, isNull);
    });

    testWidgets('Bot chit picking never exposes RoyalRoleCard and auto-advances', (tester) async {
      final controller = _createTestController();
      final players = const [
        Player(
          id: 'bot_1',
          name: 'Palace Guardian',
          seatIndex: 0,
          isBot: true,
          botProfile: BotProfile(
            difficulty: BotDifficulty.medium,
            personality: BotPersonality.cautious,
          ),
        ),
        Player(id: 'p2', name: 'Human 2', seatIndex: 1),
        Player(id: 'p3', name: 'Human 3', seatIndex: 2),
        Player(id: 'p4', name: 'Human 4', seatIndex: 3),
      ];
      controller.startMatch(players);

      await tester.pumpWidget(
        GameScope(
          controller: controller,
          child: const MaterialApp(home: ChitSelectionScreen()),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('bot_chit_picking_card')), findsOneWidget);
      expect(find.byType(RoyalRoleCard), findsNothing);

      // Advance past 1250ms bot chit delay
      await tester.pump(const Duration(milliseconds: 1300));
      await tester.pumpAndSettle();

      // Now Human 2's Pass & Play handoff appears without ever revealing Bot 1's role!
      expect(controller.state.currentPickerIndex, 1);
      expect(find.textContaining('Pass the phone'), findsOneWidget);
      expect(find.byType(RoyalRoleCard), findsNothing);
    });

    testWidgets('InterrogationScreen executes bot turn & timer expiration cleanly, and RoleRevealScreen seals bot swap', (tester) async {
      final controller = _createTestController(seed: 10);
      final setup = controller.buildMixedPlayers(
        totalPlayers: 4,
        humanCount: 1,
        rawHumanNames: ['Solo Hero'],
        botDifficulty: BotDifficulty.hard,
      );
      controller.startMatch(setup.players, targetRounds: 1, turnTimerSeconds: 1);

      // Complete chit picking deterministically for test speed
      controller.beginChitPicking();
      controller.pickChit(0);
      controller.revealCurrentChit();
      controller.confirmCurrentChit();
      while (controller.state.phase == GamePhase.chitSelection) {
        controller.performBotChitTurn();
      }
      controller.beginRankHunt();

      // Force searcher to be a bot or test timer expiration if human happens to be Raja:
      await tester.pumpWidget(
        GameScope(
          controller: controller,
          child: MaterialApp(
            home: const InterrogationScreen(),
            routes: {
              '/role-reveal': (_) => const RoleRevealScreen(),
              '/interrogation': (_) => const SizedBox.shrink(),
              '/round-result': (_) => const SizedBox.shrink(),
            },
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('local_turn_timer_badge')), findsOneWidget);

      expect(find.byKey(const ValueKey('bot_thinking_banner')), findsNothing);
      if (controller.state.currentSearcherPlayer!.isBot) {
        expect(find.textContaining('Waiting for '), findsOneWidget);
        // <= 1s timer auto-resolves before the slower bot thinking delay completes
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pump(const Duration(milliseconds: 350));
      } else {
        // Human timer (1s) expires -> fallback guess navigates cleanly!
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pump(const Duration(milliseconds: 350));
      }

      expect(find.byType(RoleRevealScreen), findsOneWidget);
      if (controller.state.latestGuess?.cardsSwapped == true &&
          controller.state.playerById(controller.state.latestGuess!.searcherPlayerId)?.isBot == true) {
        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pump();
        expect(
          find.text('Secret card stays sealed for AI privacy.'),
          findsOneWidget,
        );
      }
      // Dispose screen cleanly to verify zero dangling timers remain.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('FinalResultScreen hides Rematch (Same Roster) and exposes Play Again / Return Home', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final controller = _createTestController();
      final setup = controller.buildMixedPlayers(
        totalPlayers: 4,
        humanCount: 1,
        rawHumanNames: ['Crown Player'],
      );
      controller.startMatch(setup.players, targetRounds: 1);
      controller.beginChitPicking();
      controller.pickChit(0);
      controller.revealCurrentChit();
      controller.confirmCurrentChit();
      while (controller.state.phase == GamePhase.chitSelection) {
        controller.performBotChitTurn();
      }
      controller.beginRankHunt();
      while (controller.state.phase == GamePhase.rankHunt) {
        final target = controller.state.playerWithRole(controller.state.targetRole!)!;
        controller.submitGuess(target.id);
        controller.continueAfterFeedback();
      }
      controller.finishMatch();

      await tester.pumpWidget(
        GameScope(
          controller: controller,
          child: MaterialApp(
            home: const FinalResultScreen(),
            routes: {
              '/player-setup': (_) => const SizedBox.shrink(),
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.byKey(const ValueKey('rematch_same_players_button')),
        findsNothing,
      );
      expect(find.text('Rematch (Same Roster)'), findsNothing);
      expect(find.text('Play Again'), findsOneWidget);
      expect(find.text('Return Home'), findsOneWidget);

      await tester.tap(find.text('Play Again'));
      await tester.pumpAndSettle();
      expect(controller.state.botPlayerCount, 3);
      expect(controller.state.roundNumber, 1);
    });

    testWidgets('Human receiving Raja via Bot swap gets Reveal My New Card and reveals Raja', (tester) async {
      final fresh = _createTestController(seed: 7);
      final p = fresh.buildMixedPlayers(
        totalPlayers: 4,
        humanCount: 1,
        rawHumanNames: ['Hero'],
      ).players;
      fresh.startMatch(p, targetRounds: 1);
      fresh.beginChitPicking();
      final nonRajaIdx = fresh.state.chits
          .firstWhere((c) => c.role != RoleType.raja && c.role != RoleType.rani)
          .chitIndex;
      fresh.pickChit(nonRajaIdx);
      fresh.revealCurrentChit();
      fresh.confirmCurrentChit();
      while (fresh.state.phase == GamePhase.chitSelection) {
        fresh.performBotChitTurn();
      }
      fresh.beginRankHunt();
      // Bot Raja guesses human Hero wrongly -> Hero now holds Raja!
      expect(fresh.state.currentSearcherPlayer!.isBot, isTrue);
      fresh.submitGuess(p.first.id);
      expect(fresh.state.assignments[p.first.id], RoleType.raja);

      await tester.pumpWidget(
        GameScope(
          controller: fresh,
          child: MaterialApp(
            home: const RoleRevealScreen(),
            routes: {
              '/interrogation': (_) => const SizedBox.shrink(),
              '/round-result': (_) => const SizedBox.shrink(),
            },
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1250));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(find.text('Reveal My New Card'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('reveal_swapped_card_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pump();
      expect(find.byKey(const ValueKey('verdict_auto_continue_banner')), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  });
}
