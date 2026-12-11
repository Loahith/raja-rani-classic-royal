import 'role.dart';

/// Represents a single folded chit in the secret chit selection phase.
class Chit {
  const Chit({
    required this.chitIndex,
    required this.role,
    this.pickedByPlayerId,
    this.isRevealedToCurrentPlayer = false,
    this.isConfirmed = false,
  });

  final int chitIndex;
  final RoleType role;
  final String? pickedByPlayerId;
  final bool isRevealedToCurrentPlayer;
  final bool isConfirmed;

  bool get isPicked => pickedByPlayerId != null;

  Chit copyWith({
    int? chitIndex,
    RoleType? role,
    String? pickedByPlayerId,
    bool clearPicker = false,
    bool? isRevealedToCurrentPlayer,
    bool? isConfirmed,
  }) {
    return Chit(
      chitIndex: chitIndex ?? this.chitIndex,
      role: role ?? this.role,
      pickedByPlayerId:
          clearPicker ? null : (pickedByPlayerId ?? this.pickedByPlayerId),
      isRevealedToCurrentPlayer:
          isRevealedToCurrentPlayer ?? this.isRevealedToCurrentPlayer,
      isConfirmed: isConfirmed ?? this.isConfirmed,
    );
  }
}
