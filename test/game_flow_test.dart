import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:raja_rani_classic_royal/app/app.dart';
import 'package:raja_rani_classic_royal/core/controllers/game_controller.dart';
import 'package:raja_rani_classic_royal/core/models/game_state.dart';
import 'package:raja_rani_classic_royal/core/models/player.dart';
import 'package:raja_rani_classic_royal/core/models/role.dart';
import 'package:raja_rani_classic_royal/core/services/audio_service.dart';
import 'package:raja_rani_classic_royal/core/services/rank_chain_service.dart';
import 'package:raja_rani_classic_royal/core/services/role_assignment_service.dart';
import 'package:raja_rani_classic_royal/core/services/round_manager.dart';
import 'package:raja_rani_classic_royal/core/services/settings_storage.dart';
import 'package:raja_rani_classic_royal/features/chit_selection/chit_selection_screen.dart';

void main() {
  group('RankChainService & RoundManager', () {
    test('rank chains follow descending hierarchy for 4 to 8 players', () {
      const chainService = RankChainService();
      expect(chainService.rankChainForPlayerCount(4), [
        RoleType.raja,
        RoleType.rani,
        RoleType.police,
        RoleType.thief,
      ]);
      expect(chainService.rankChainForPlayerCount(5), [
        RoleType.raja,
        RoleType.rani,
        RoleType.mantri,
        RoleType.police,
        RoleType.thief,
      ]);
      expect(chainService.rankChainForPlayerCount(6), [
        RoleType.raja,
        RoleType.rani,
        RoleType.mantri,
        RoleType.soldier,
        RoleType.police,
        RoleType.thief,
      ]);
      expect(chainService.rankChainForPlayerCount(7), [
        RoleType.raja,
        RoleType.rani,
        RoleType.rajkumar,
        RoleType.mantri,
        RoleType.soldier,
        RoleType.police,
        RoleType.thief,
      ]);
      expect(chainService.rankChainForPlayerCount(8), [
        RoleType.raja,
        RoleType.rani,
        RoleType.rajkumar,
        RoleType.mantri,
        RoleType.senapati,
        RoleType.soldier,
        RoleType.police,
        RoleType.thief,
      ]);
    });

    test('wrong guess swaps cards, transfers active rank, and scores final cards held', () {
      final roundManager = RoundManager(
        roleAssignmentService: RoleAssignmentService(random: Random(7)),
      );

      final players = const [
        Player(id: 'p1', name: 'Aarav', seatIndex: 0),
        Player(id: 'p2', name: 'Diya', seatIndex: 1),
        Player(id: 'p3', name: 'Kabir', seatIndex: 2),
        Player(id: 'p4', name: 'Meera', seatIndex: 3),
      ];

      var state = roundManager.startMatch(players);
      for (var i = 0; i < players.length; i++) {
        state = roundManager.beginChitPicking(state);
        state = roundManager.pickChit(state, i);
        state = roundManager.revealCurrentChit(state);
        state = roundManager.confirmCurrentChit(state);
      }

      // After chits, Raja is revealed first!
      expect(state.phase, GamePhase.kingReveal);
      final originalKing = state.kingPlayer!;
      final originalThief = state.thiefPlayer!;
      final originalQueen = state.playerWithRole(RoleType.rani)!;
      final originalPolice = state.policePlayer!;

      state = roundManager.beginRankHunt(state);
      expect(state.phase, GamePhase.rankHunt);
      expect(state.currentSearcherPlayerId, originalKing.id);
      expect(state.currentSearcherRole, RoleType.raja);
      expect(state.targetRole, RoleType.rani);

      // Raja guesses wrong (picks Thief instead of Rani) -> cards swap!
      state = roundManager.submitGuess(state, originalThief.id);
      expect(state.phase, GamePhase.guessFeedback);
      expect(state.latestGuess?.cardsSwapped, isTrue);
      expect(state.assignments[originalThief.id], RoleType.raja);
      expect(state.assignments[originalKing.id], RoleType.thief);
      expect(state.currentSearcherPlayerId, originalThief.id);
      expect(state.currentSearcherRole, RoleType.raja);
      expect(state.targetRole, RoleType.rani);

      // Continue after swap feedback -> new Raja (originalThief) searches for Rani!
      state = roundManager.continueAfterFeedback(state);
      expect(state.phase, GamePhase.rankHunt);

      // New Raja correctly finds Rani!
      state = roundManager.submitGuess(state, originalQueen.id);
      expect(state.latestGuess?.isCorrect, isTrue);
      expect(state.confirmedPlayerIds.contains(originalThief.id), isTrue);
      expect(state.currentSearcherPlayerId, originalQueen.id);
      expect(state.currentSearcherRole, RoleType.rani);
      expect(state.targetRole, RoleType.police);

      // Rani finds Police!
      state = roundManager.continueAfterFeedback(state);
      state = roundManager.submitGuess(state, originalPolice.id);
      expect(state.latestGuess?.isCorrect, isTrue);
      expect(state.currentSearcherPlayerId, originalPolice.id);
      expect(state.currentSearcherRole, RoleType.police);
      expect(state.targetRole, RoleType.thief);

      // Police catches the new Thief (originalKing)!
      state = roundManager.continueAfterFeedback(state);
      state = roundManager.submitGuess(state, originalKing.id);
      expect(state.latestGuess?.isCorrect, isTrue);
      expect(state.targetRole, isNull);

      state = roundManager.continueAfterFeedback(state);
      expect(state.phase, GamePhase.roundResult);
      // Scores match final cards held after the swap!
      expect(state.playerById(originalThief.id)?.totalScore, 1000);
      expect(state.playerById(originalQueen.id)?.totalScore, 500);
      expect(state.playerById(originalPolice.id)?.totalScore, 100);
      expect(state.playerById(originalKing.id)?.totalScore, 0);

      // Start Round 2 preserving cumulative scores.
      state = roundManager.startNextRound(state);
      expect(state.roundNumber, 2);
      expect(state.playerById(originalThief.id)?.totalScore, 1000);
    });
  });

  group('Widget full gameplay flow', () {
    testWidgets('Home -> Setup -> Chits -> King Reveal -> Rank Hunt with Swap -> Scoreboard -> Final', (tester) async {
      final controller = GameController(
        roundManager: RoundManager(
          roleAssignmentService: RoleAssignmentService(random: Random(12)),
        ),
        settingsStorage: InMemorySettingsStorage(),
        audioService: NoopAudioService(),
      );

      await tester.pumpWidget(RajaRaniApp(controller: controller));
      expect(find.byKey(const ValueKey('home_front_artwork')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_settings_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_how_to_play_button')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('home_play_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      for (var i = 0; i < 4; i++) {
        await tester.tap(find.textContaining('Ready'));
        await tester.pumpAndSettle();
        final chitFinder = find.byKey(ValueKey('chit_card_$i'));
        await tester.scrollUntilVisible(
          chitFinder,
          180,
          scrollable: find.descendant(
            of: find.byType(GridView),
            matching: find.byType(Scrollable),
          ),
        );
        await tester.ensureVisible(chitFinder);
        await tester.pumpAndSettle();
        await tester.tap(chitFinder);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reveal My Role'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue (Hide Role)'));
        await tester.pumpAndSettle();
      }

      // Public Raja (King) Reveal screen.
      expect(find.text('THE ROYAL KING (RAJA) IS'), findsOneWidget);
      await tester.tap(find.text('Start Royal Hunt'));
      await tester.pumpAndSettle();

      // Step 1: Raja picks a wrong player first to exercise card swap in UI.
      final wrongTarget = controller
          .eligibleTargets()
          .firstWhere((p) => controller.state.assignments[p.id] != RoleType.rani);
      await tester.tap(find.byKey(ValueKey('target_${wrongTarget.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Rani Guess'));
      await tester.pumpAndSettle();

      expect(find.text('WRONG GUESS — CARDS SWAPPED!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reveal My New Card'));
      await tester.pumpAndSettle();
      // Auto-continues after reveal without asking to tap Continue
      await tester.pump(const Duration(milliseconds: 1900));
      await tester.pumpAndSettle();

      // Now finish the remaining chain cleanly by picking each targetRole accurately.
      while (controller.state.phase == GamePhase.rankHunt) {
        final targetRole = controller.state.targetRole!;
        final targetPlayer = controller.state.playerWithRole(targetRole)!;
        await tester.tap(find.byKey(ValueKey('target_${targetPlayer.id}')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Guess'));
        await tester.pumpAndSettle();

        // Verdict auto-continues after brief display without requiring a Continue tap
        await tester.pump(const Duration(milliseconds: 2400));
        await tester.pumpAndSettle();
      }

      expect(find.text('Round 1 Results'), findsOneWidget);
      await tester.tap(find.text('Continue to Final Results'));
      await tester.pumpAndSettle();

      expect(find.text('Final Royal Standings'), findsOneWidget);
      expect(find.text('Play Again'), findsOneWidget);
      expect(find.text('Return Home'), findsOneWidget);
    });

    testWidgets('Player Setup avatar picker supports cartoon categories and updates player avatarId', (tester) async {
      final controller = GameController(
        roundManager: RoundManager(
          roleAssignmentService: RoleAssignmentService(random: Random(12)),
        ),
        settingsStorage: InMemorySettingsStorage(),
        audioService: NoopAudioService(),
      );

      await tester.pumpWidget(RajaRaniApp(controller: controller));
      await tester.tap(find.byKey(const ValueKey('home_play_button')));
      await tester.pumpAndSettle();

      // Tap on Seat 1's avatar to open avatar bottom sheet
      final avatarPickerButton = find.byTooltip('Choose avatar').first;
      expect(avatarPickerButton, findsOneWidget);
      await tester.tap(avatarPickerButton);
      await tester.pumpAndSettle();

      // Verify bottom sheet title and categories
      expect(find.text('Choose Avatar for Seat 1'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Tom & Jerry'), findsOneWidget);

      // Select Tom & Jerry category
      await tester.tap(find.text('Tom & Jerry'));
      await tester.pumpAndSettle();
      expect(find.text('Tom'), findsOneWidget);
      expect(find.text('Jerry'), findsOneWidget);

      // Pick Tom
      await tester.tap(find.text('Tom'));
      await tester.pumpAndSettle();

      // Bottom sheet should close
      expect(find.text('Choose Avatar for Seat 1'), findsNothing);

      // Start game and verify Player 1 has avatarId = 'tom'
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      expect(controller.state.players.first.avatarId, 'tom');
    });

    testWidgets('Chit selection auto-scrolls player progress strip as turns advance', (tester) async {
      final controller = GameController(
        roundManager: RoundManager(
          roleAssignmentService: RoleAssignmentService(random: Random(42)),
        ),
        settingsStorage: InMemorySettingsStorage(),
        audioService: NoopAudioService(),
      );

      final players = List.generate(
        8,
        (i) => Player(id: 'p$i', name: 'Player ${i + 1}', seatIndex: i),
      );
      controller.startMatch(players);

      await tester.pumpWidget(
        MaterialApp(
          home: GameScope(
            controller: controller,
            child: const ChitSelectionScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final stripFinder = find.byType(SingleChildScrollView).first;
      expect(
        find.descendant(of: stripFinder, matching: find.text('Player 1')),
        findsOneWidget,
      );

      // Advance through players 1 to 7
      for (var i = 0; i < 7; i++) {
        controller.beginChitPicking();
        await tester.pump(const Duration(milliseconds: 200));
        controller.pickChit(i);
        await tester.pump(const Duration(milliseconds: 200));
        controller.revealCurrentChit();
        await tester.pump(const Duration(milliseconds: 200));
        controller.confirmCurrentChit();
        await tester.pump(const Duration(milliseconds: 450));
      }

      expect(controller.state.currentPickerIndex, 7);
      expect(
        find.descendant(of: stripFinder, matching: find.text('Player 8')),
        findsOneWidget,
      );
    });

    testWidgets('Match Configuration removes Match Length, Bot Personalities, and Turn Timer and starts cleanly', (tester) async {
      final controller = GameController(
        roundManager: RoundManager(
          roleAssignmentService: RoleAssignmentService(random: Random(12)),
        ),
        settingsStorage: InMemorySettingsStorage(),
        audioService: NoopAudioService(),
      );

      await tester.pumpWidget(RajaRaniApp(controller: controller));
      await tester.tap(find.byKey(const ValueKey('home_play_button')));
      await tester.pumpAndSettle();

      expect(find.text('Match Configuration'), findsOneWidget);
      expect(find.text('Match Length'), findsNothing);
      expect(find.text('Bot Personalities'), findsNothing);
      expect(find.text('Turn Timer'), findsNothing);

      // Start game with default configuration
      await tester.tap(find.text('Start Game'));
      await tester.pumpAndSettle();

      expect(controller.state.phase, GamePhase.chitSelection);
      expect(controller.state.targetRounds, 1);
      expect(find.text('Round 1 • Secret Chits'), findsOneWidget);
    });
  });
}
