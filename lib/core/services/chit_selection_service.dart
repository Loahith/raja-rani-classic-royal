import '../models/chit.dart';
import '../models/game_state.dart';
import '../models/role.dart';

/// Manages secret face-down chit creation, seat-order picking, and private reveals.
class ChitSelectionService {
  const ChitSelectionService();

  /// Builds face-down chits from a pre-shuffled [roles] list.
  List<Chit> createChits(List<RoleType> roles) {
    return List<Chit>.generate(
      roles.length,
      (index) => Chit(chitIndex: index, role: roles[index]),
      growable: false,
    );
  }

  /// Transitions the current player from privacy handoff screen to chit selection.
  GameState beginPickingForCurrentPlayer(GameState state) {
    _assertChitPhase(state);
    if (state.chitTurnStage != ChitTurnStage.awaitingPrivacyHandoff) {
      throw StateError('Cannot begin picking from stage ${state.chitTurnStage}.');
    }
    return state.copyWith(chitTurnStage: ChitTurnStage.selectingChit);
  }

  /// Assigns the unpicked chit at [chitIndex] to the current seat-order player.
  GameState pickChit(GameState state, int chitIndex) {
    _assertChitPhase(state);
    if (state.chitTurnStage != ChitTurnStage.selectingChit) {
      throw StateError('Cannot pick a chit during ${state.chitTurnStage}.');
    }
    if (chitIndex < 0 || chitIndex >= state.chits.length) {
      throw RangeError.index(chitIndex, state.chits, 'chitIndex');
    }

    final picker = state.currentPicker;
    if (picker == null) {
      throw StateError('No active player to pick a chit.');
    }

    final targetChit = state.chits[chitIndex];
    if (targetChit.isPicked) {
      throw StateError('Chit $chitIndex has already been picked.');
    }

    final updatedChits = state.chits.map((chit) {
      if (chit.chitIndex == chitIndex) {
        return chit.copyWith(
          pickedByPlayerId: picker.id,
          isRevealedToCurrentPlayer: false,
          isConfirmed: false,
        );
      }
      return chit;
    }).toList(growable: false);

    final updatedAssignments = Map<String, RoleType>.from(state.assignments)
      ..[picker.id] = targetChit.role;

    return state.copyWith(
      chits: updatedChits,
      assignments: Map<String, RoleType>.unmodifiable(updatedAssignments),
      chitTurnStage: ChitTurnStage.chitPickedFaceDown,
    );
  }

  /// Reveals the current player's picked chit privately.
  GameState revealPickedChit(GameState state) {
    _assertChitPhase(state);
    if (state.chitTurnStage != ChitTurnStage.chitPickedFaceDown) {
      throw StateError('Cannot reveal chit during ${state.chitTurnStage}.');
    }
    final activeChit = state.activePickedChit;
    if (activeChit == null) {
      throw StateError('Current player has not picked a chit yet.');
    }

    final updatedChits = state.chits.map((chit) {
      if (chit.chitIndex == activeChit.chitIndex) {
        return chit.copyWith(isRevealedToCurrentPlayer: true);
      }
      return chit;
    }).toList(growable: false);

    return state.copyWith(
      chits: updatedChits,
      chitTurnStage: ChitTurnStage.roleRevealedPrivately,
    );
  }

  /// Hides the current player's role and advances to the next player or Police reveal.
  GameState confirmAndHideChit(GameState state) {
    _assertChitPhase(state);
    if (state.chitTurnStage != ChitTurnStage.roleRevealedPrivately) {
      throw StateError('Cannot confirm chit during ${state.chitTurnStage}.');
    }
    final activeChit = state.activePickedChit;
    if (activeChit == null) {
      throw StateError('No active revealed chit to confirm.');
    }

    final updatedChits = state.chits.map((chit) {
      if (chit.chitIndex == activeChit.chitIndex) {
        return chit.copyWith(
          isRevealedToCurrentPlayer: false,
          isConfirmed: true,
        );
      }
      return chit;
    }).toList(growable: false);

    final nextPickerIndex = state.currentPickerIndex + 1;
    final allDone = nextPickerIndex >= state.players.length;

    return state.copyWith(
      chits: updatedChits,
      currentPickerIndex: nextPickerIndex,
      chitTurnStage: allDone
          ? ChitTurnStage.phaseComplete
          : ChitTurnStage.awaitingPrivacyHandoff,
      phase: allDone ? GamePhase.kingReveal : GamePhase.chitSelection,
    );
  }

  void _assertChitPhase(GameState state) {
    if (state.phase != GamePhase.chitSelection) {
      throw StateError('Expected chitSelection phase, got ${state.phase}.');
    }
  }
}
