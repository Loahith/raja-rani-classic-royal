import 'package:flutter_test/flutter_test.dart';
import 'package:raja_rani_classic_royal/core/models/game_state.dart';
import 'package:raja_rani_classic_royal/core/models/player.dart';
import 'package:raja_rani_classic_royal/core/models/role.dart';
import 'package:raja_rani_classic_royal/core/services/match_result_manager.dart';
import 'package:raja_rani_classic_royal/core/services/scoring_service.dart';

void main() {
  const scoringService = ScoringService();
  const matchResultManager = MatchResultManager();

  group('ScoringService & MatchResultManager', () {
    test('8. Raja scoring gives 1000 points regardless of Thief outcome', () {
      expect(scoringService.pointsForRole(RoleType.raja, thiefCaught: true), 1000);
      expect(scoringService.pointsForRole(RoleType.raja, thiefCaught: false), 1000);
    });

    test('9. Rani scoring gives 500 points regardless of Thief outcome', () {
      expect(scoringService.pointsForRole(RoleType.rani, thiefCaught: true), 500);
      expect(scoringService.pointsForRole(RoleType.rani, thiefCaught: false), 500);
    });

    test('10. Fixed role scoring for Rajkumar, Mantri, Senapati, and Soldier', () {
      expect(scoringService.pointsForRole(RoleType.rajkumar, thiefCaught: true), 400);
      expect(scoringService.pointsForRole(RoleType.mantri, thiefCaught: false), 300);
      expect(scoringService.pointsForRole(RoleType.senapati, thiefCaught: true), 250);
      expect(scoringService.pointsForRole(RoleType.soldier, thiefCaught: false), 200);
    });

    test('11. Police catches Thief awards 100 to Police and 0 to Thief', () {
      final players = const [
        Player(id: 'p1', name: 'P1', seatIndex: 0),
        Player(id: 'p2', name: 'P2', seatIndex: 1),
        Player(id: 'p3', name: 'P3', seatIndex: 2),
        Player(id: 'p4', name: 'P4', seatIndex: 3),
      ];
      final finalAssignments = const {
        'p1': RoleType.raja,
        'p2': RoleType.rani,
        'p3': RoleType.police,
        'p4': RoleType.thief,
      };

      final result = scoringService.scoreRound(
        roundNumber: 1,
        players: players,
        finalAssignments: finalAssignments,
        guessHistory: const [],
        thiefCaught: true,
      );

      final scores = {
        for (final entry in result.summary.playerScores)
          entry.playerId: entry.pointsEarned,
      };
      expect(scores['p1'], 1000);
      expect(scores['p2'], 500);
      expect(scores['p3'], 100);
      expect(scores['p4'], 0);
    });

    test('12. Thief escaped scoring awards 0 to Police and 100 to Thief', () {
      final players = const [
        Player(id: 'p1', name: 'P1', seatIndex: 0),
        Player(id: 'p2', name: 'P2', seatIndex: 1),
        Player(id: 'p3', name: 'P3', seatIndex: 2),
        Player(id: 'p4', name: 'P4', seatIndex: 3),
      ];
      final finalAssignments = const {
        'p1': RoleType.raja,
        'p2': RoleType.rani,
        'p3': RoleType.police,
        'p4': RoleType.thief,
      };

      final result = scoringService.scoreRound(
        roundNumber: 1,
        players: players,
        finalAssignments: finalAssignments,
        guessHistory: const [],
        thiefCaught: false,
      );

      final scores = {
        for (final entry in result.summary.playerScores)
          entry.playerId: entry.pointsEarned,
      };
      expect(scores['p1'], 1000);
      expect(scores['p2'], 500);
      expect(scores['p3'], 0);
      expect(scores['p4'], 100);
    });

    test('13. Cumulative score calculation across multiple rounds', () {
      final round1Players = const [
        Player(id: 'p1', name: 'Aarav', seatIndex: 0, totalScore: 1000),
        Player(id: 'p2', name: 'Diya', seatIndex: 1, totalScore: 500),
        Player(id: 'p3', name: 'Kabir', seatIndex: 2, totalScore: 100),
        Player(id: 'p4', name: 'Meera', seatIndex: 3, totalScore: 0),
      ];
      final round2Assignments = const {
        'p1': RoleType.thief,
        'p2': RoleType.raja,
        'p3': RoleType.police,
        'p4': RoleType.rani,
      };

      final result = scoringService.scoreRound(
        roundNumber: 2,
        players: round1Players,
        finalAssignments: round2Assignments,
        guessHistory: const [],
        thiefCaught: false,
      );

      final totals = {
        for (final player in result.updatedPlayers) player.id: player.totalScore,
      };
      expect(totals['p1'], 1100);
      expect(totals['p2'], 1500);
      expect(totals['p3'], 100);
      expect(totals['p4'], 500);
    });

    test('14. Shared winner calculation recognizes multiple tied top scorers', () {
      final state = GameState(
        players: const [
          Player(id: 'p1', name: 'Aarav', seatIndex: 0, totalScore: 1500),
          Player(id: 'p2', name: 'Diya', seatIndex: 1, totalScore: 1500),
          Player(id: 'p3', name: 'Kabir', seatIndex: 2, totalScore: 600),
          Player(id: 'p4', name: 'Meera', seatIndex: 3, totalScore: 100),
        ],
        roundNumber: 2,
        phase: GamePhase.matchResult,
        assignments: const {
          'p1': RoleType.raja,
          'p2': RoleType.rani,
          'p3': RoleType.police,
          'p4': RoleType.thief,
        },
      );

      final matchResult = matchResultManager.buildMatchResult(state);
      expect(matchResult.hasSharedWinners, isTrue);
      expect(matchResult.winners.map((w) => w.id), ['p1', 'p2']);
      expect(matchResult.rankings[0].rank, 1);
      expect(matchResult.rankings[1].rank, 1);
      expect(matchResult.rankings[2].rank, 3);
      expect(matchResult.rankings[3].rank, 4);
    });
  });
}
