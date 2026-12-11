import 'bot_models.dart';
import 'role.dart';

/// Represents a participant seated in the match.
///
/// Includes [avatarRole], [isBot], [botProfile], and [isRemote] metadata fields
/// for Stage 2 avatars, Stage 6 online multiplayer, and Stage 8 AI bots.
class Player {
  const Player({
    required this.id,
    required this.name,
    required this.seatIndex,
    this.totalScore = 0,
    this.avatarRole,
    this.avatarId,
    this.isBot = false,
    this.isRemote = false,
    this.botProfile,
  });

  final String id;
  final String name;
  final int seatIndex;
  final int totalScore;
  final RoleType? avatarRole;
  final String? avatarId;
  final bool isBot;
  final bool isRemote;
  final BotProfile? botProfile;

  Player copyWith({
    String? id,
    String? name,
    int? seatIndex,
    int? totalScore,
    RoleType? avatarRole,
    String? avatarId,
    bool? isBot,
    bool? isRemote,
    BotProfile? botProfile,
    bool clearBotProfile = false,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      seatIndex: seatIndex ?? this.seatIndex,
      totalScore: totalScore ?? this.totalScore,
      avatarRole: avatarRole ?? this.avatarRole,
      avatarId: avatarId ?? this.avatarId,
      isBot: isBot ?? this.isBot,
      isRemote: isRemote ?? this.isRemote,
      botProfile: clearBotProfile ? null : (botProfile ?? this.botProfile),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Player &&
        other.id == id &&
        other.name == name &&
        other.seatIndex == seatIndex &&
        other.totalScore == totalScore &&
        other.avatarRole == avatarRole &&
        other.avatarId == avatarId &&
        other.isBot == isBot &&
        other.isRemote == isRemote &&
        other.botProfile == botProfile;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        seatIndex,
        totalScore,
        avatarRole,
        avatarId,
        isBot,
        isRemote,
        botProfile,
      );
}
