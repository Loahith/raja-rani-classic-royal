import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:raja_rani_classic_royal/core/models/player.dart';
import 'package:raja_rani_classic_royal/core/models/role.dart';
import 'package:raja_rani_classic_royal/core/services/dealer_turn_service.dart';
import 'package:raja_rani_classic_royal/core/services/role_assignment_service.dart';

List<Player> _buildPlayers(int count) {
  return List<Player>.generate(
    count,
    (i) => Player(id: 'p_$i', name: 'Player ${i + 1}', seatIndex: i),
    growable: false,
  );
}

void main() {
  group('RoleAssignmentService', () {
    final service = RoleAssignmentService(random: Random(42));

    test('1. Four-player role assignment matches exact lineup', () {
      final players = _buildPlayers(4);
      final assigned = service.assignRoles(players);

      expect(assigned.length, 4);
      expect(
        assigned.values.toSet(),
        equals({
          RoleType.raja,
          RoleType.rani,
          RoleType.police,
          RoleType.thief,
        }),
      );
    });

    test('2. Five-player role assignment matches exact lineup', () {
      final players = _buildPlayers(5);
      final assigned = service.assignRoles(players);

      expect(assigned.length, 5);
      expect(
        assigned.values.toSet(),
        equals({
          RoleType.raja,
          RoleType.rani,
          RoleType.mantri,
          RoleType.police,
          RoleType.thief,
        }),
      );
    });

    test('3. Six-player role assignment matches exact lineup', () {
      final players = _buildPlayers(6);
      final assigned = service.assignRoles(players);

      expect(assigned.length, 6);
      expect(
        assigned.values.toSet(),
        equals({
          RoleType.raja,
          RoleType.rani,
          RoleType.mantri,
          RoleType.soldier,
          RoleType.police,
          RoleType.thief,
        }),
      );
    });

    test('4. Seven-player role assignment matches exact lineup', () {
      final players = _buildPlayers(7);
      final assigned = service.assignRoles(players);

      expect(assigned.length, 7);
      expect(
        assigned.values.toSet(),
        equals({
          RoleType.raja,
          RoleType.rani,
          RoleType.rajkumar,
          RoleType.mantri,
          RoleType.soldier,
          RoleType.police,
          RoleType.thief,
        }),
      );
    });

    test('5. Eight-player role assignment matches exact lineup', () {
      final players = _buildPlayers(8);
      final assigned = service.assignRoles(players);

      expect(assigned.length, 8);
      expect(
        assigned.values.toSet(),
        equals({
          RoleType.raja,
          RoleType.rani,
          RoleType.rajkumar,
          RoleType.mantri,
          RoleType.senapati,
          RoleType.soldier,
          RoleType.police,
          RoleType.thief,
        }),
      );
    });

    test('6 & 7. Every player receives exactly one role with no duplicates', () {
      for (var count = 4; count <= 8; count++) {
        for (var trial = 0; trial < 10; trial++) {
          final players = _buildPlayers(count);
          final assigned = service.assignRoles(players);

          expect(assigned.keys.toSet(), players.map((p) => p.id).toSet());
          expect(assigned.values.length, count);
          expect(assigned.values.toSet().length, count);
        }
      }
    });

    test('15. Invalid player count prevention throws ArgumentError and fails setup validation', () {
      expect(() => service.assignRoles(_buildPlayers(0)), throwsArgumentError);
      expect(() => service.assignRoles(_buildPlayers(3)), throwsArgumentError);
      expect(() => service.assignRoles(_buildPlayers(9)), throwsArgumentError);

      const dealerService = DealerAndTurnService();
      expect(dealerService.validateAndBuildPlayers(['A', 'B', 'C']).isValid, isFalse);
      expect(
        dealerService
            .validateAndBuildPlayers(List.filled(9, 'Name'))
            .isValid,
        isFalse,
      );
      expect(
        dealerService
            .validateAndBuildPlayers(['Aarav', 'aarav', 'Diya', 'Kabir'])
            .isValid,
        isFalse,
      );
    });
  });
}
