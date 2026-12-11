import 'avatar_catalog.dart';
import 'player.dart';
import 'role.dart';

/// AI skill levels scaling deductive accuracy without peeking at hidden roles.
enum BotDifficulty {
  easy,
  medium,
  hard,
}

extension BotDifficultyInfo on BotDifficulty {
  String get displayName {
    switch (this) {
      case BotDifficulty.easy:
        return 'Easy';
      case BotDifficulty.medium:
        return 'Medium';
      case BotDifficulty.hard:
        return 'Hard';
    }
  }

  String get description {
    switch (this) {
      case BotDifficulty.easy:
        return 'Simple guesses for casual court play.';
      case BotDifficulty.medium:
        return 'Tracks public clues and recent swaps with balanced risk.';
      case BotDifficulty.hard:
        return 'Strategic deduction from swap history and elimination.';
    }
  }

  Duration get baseThinkingDelay {
    switch (this) {
      case BotDifficulty.easy:
        return const Duration(milliseconds: 1800);
      case BotDifficulty.medium:
        return const Duration(milliseconds: 2400);
      case BotDifficulty.hard:
        return const Duration(milliseconds: 2800);
    }
  }
}

/// Distinct behavioral personalities shaping target preferences and reactions.
enum BotPersonality {
  confident,
  cautious,
  tricky,
  analytical,
  random,
}

extension BotPersonalityInfo on BotPersonality {
  String get displayName {
    switch (this) {
      case BotPersonality.confident:
        return 'Confident';
      case BotPersonality.cautious:
        return 'Cautious';
      case BotPersonality.tricky:
        return 'Tricky';
      case BotPersonality.analytical:
        return 'Analytical';
      case BotPersonality.random:
        return 'Random';
    }
  }

  double get thinkingMultiplier {
    switch (this) {
      case BotPersonality.confident:
        return 0.85;
      case BotPersonality.cautious:
        return 1.20;
      case BotPersonality.tricky:
        return 0.95;
      case BotPersonality.analytical:
        return 1.15;
      case BotPersonality.random:
        return 0.80;
    }
  }

  String thinkingLine(String botName, RoleType targetRole) {
    final targetName = RoleCatalog.of(targetRole).displayName;
    switch (this) {
      case BotPersonality.confident:
        return '$botName steps forward boldly to name the $targetName...';
      case BotPersonality.cautious:
        return '$botName carefully weighs every suspect for $targetName...';
      case BotPersonality.tricky:
        return '$botName scans the court with a playful smirk...';
      case BotPersonality.analytical:
        return '$botName reviews past accusations and card swaps...';
      case BotPersonality.random:
        return '$botName trusts royal instinct to spot the $targetName...';
    }
  }

  String reactionLine({
    required String botName,
    required bool isCorrect,
    required bool isFinalCatch,
  }) {
    if (isFinalCatch) {
      switch (this) {
        case BotPersonality.confident:
          return '$botName declares: "Justice serves the crown!"';
        case BotPersonality.cautious:
          return '$botName sighs in relief: "The Thief is finally caught."';
        case BotPersonality.tricky:
          return '$botName winks: "Nowhere left to hide!"';
        case BotPersonality.analytical:
          return '$botName confirms: "Every clue led right here."';
        case BotPersonality.random:
          return '$botName cheers: "What a catch for the court!"';
      }
    }
    if (isCorrect) {
      switch (this) {
        case BotPersonality.confident:
          return '$botName nods proudly: "Right on target!"';
        case BotPersonality.cautious:
          return '$botName exhales: "Glad that suspicion held true."';
        case BotPersonality.tricky:
          return '$botName grins: "Did not expect me to spot that, did you?"';
        case BotPersonality.analytical:
          return '$botName notes: "Deduction verified."';
        case BotPersonality.random:
          return '$botName smiles: "Lucky break or pure skill!"';
      }
    }
    switch (this) {
      case BotPersonality.confident:
        return '$botName laughs it off: "A bold gamble—cards swapped!"';
      case BotPersonality.cautious:
        return '$botName winces: "Hmm, that swap shifts the court."';
      case BotPersonality.tricky:
        return '$botName chuckles: "Keep everyone guessing!"';
      case BotPersonality.analytical:
        return '$botName mutters: "Recalculating after the swap..."';
      case BotPersonality.random:
        return '$botName shrugs playfully: "Fate wanted a swap!"';
    }
  }
}

/// Offline match creation modes on PlayerSetupScreen.
enum LocalMatchMode {
  friends,
  aiOnly,
  custom,
}

extension LocalMatchModeInfo on LocalMatchMode {
  String get displayName {
    switch (this) {
      case LocalMatchMode.friends:
        return 'Play with Friends';
      case LocalMatchMode.aiOnly:
        return 'Play with AI';
      case LocalMatchMode.custom:
        return 'Custom Match';
    }
  }

  String get subtitle {
    switch (this) {
      case LocalMatchMode.friends:
        return 'Pass & Play on one device with human players';
      case LocalMatchMode.aiOnly:
        return 'Solo challenge against smart royal bots';
      case LocalMatchMode.custom:
        return 'Mix human friends and AI bots (4–8 players)';
    }
  }
}

/// Metadata attached to AI-controlled [Player] instances.
class BotProfile {
  const BotProfile({
    required this.difficulty,
    required this.personality,
  });

  final BotDifficulty difficulty;
  final BotPersonality personality;

  BotProfile copyWith({
    BotDifficulty? difficulty,
    BotPersonality? personality,
  }) {
    return BotProfile(
      difficulty: difficulty ?? this.difficulty,
      personality: personality ?? this.personality,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BotProfile &&
        other.difficulty == difficulty &&
        other.personality == personality;
  }

  @override
  int get hashCode => Object.hash(difficulty, personality);
}

/// Publicly visible guess event scrubbed of any third-party hidden role secrets.
class BotPublicGuessEvent {
  const BotPublicGuessEvent({
    required this.searcherPlayerId,
    required this.searcherRole,
    required this.targetRole,
    required this.guessedPlayerId,
    required this.isCorrect,
    this.privateReceivedRoleForBot,
    this.privateGivenRoleByTargetBot,
  });

  final String searcherPlayerId;
  final RoleType searcherRole;
  final RoleType targetRole;
  final String guessedPlayerId;
  final bool isCorrect;

  /// Populated ONLY when this bot was [searcherPlayerId] and received [guessedPlayerId]'s card.
  final RoleType? privateReceivedRoleForBot;

  /// Populated ONLY when this bot was [guessedPlayerId] and handed away its own prior card.
  final RoleType? privateGivenRoleByTargetBot;

  bool get cardsSwapped => !isCorrect;
}

/// Strictly sanitized read-only view passed to AI services.
///
/// Contains ZERO access to other players' hidden role assignments so AI bots can
/// only reason from their own private card and legitimate public observations.
class BotKnowledgeView {
  const BotKnowledgeView({
    required this.botPlayerId,
    required this.ownRole,
    required this.players,
    required this.roundNumber,
    required this.targetRounds,
    required this.dealerIndex,
    required this.publicRajaPlayerId,
    required this.confirmedRoles,
    required this.currentSearcherPlayerId,
    required this.currentSearcherRole,
    required this.targetRole,
    required this.eligibleTargets,
    required this.publicGuessEvents,
    required this.difficulty,
    required this.personality,
  });

  final String botPlayerId;
  final RoleType? ownRole;
  final List<Player> players;
  final int roundNumber;
  final int targetRounds;
  final int dealerIndex;
  final String? publicRajaPlayerId;
  final Map<String, RoleType> confirmedRoles;
  final String currentSearcherPlayerId;
  final RoleType currentSearcherRole;
  final RoleType targetRole;
  final List<Player> eligibleTargets;
  final List<BotPublicGuessEvent> publicGuessEvents;
  final BotDifficulty difficulty;
  final BotPersonality personality;

  int get playerCount => players.length;
}

/// Output produced by [BotDecisionService] for a single AI turn.
class BotDecision {
  const BotDecision({
    required this.targetPlayerId,
    required this.confidence,
    required this.reasoningTag,
  });

  final String targetPlayerId;
  final double confidence;
  final String reasoningTag;
}

/// Varied royal bot names, avatars, and personality templates.
class BotRosterCatalog {
  const BotRosterCatalog._();

  static const List<String> botNames = [
    'Royal Warrior',
    'Palace Guardian',
    'Clever Minister',
    'Shadow Thief',
    'Royal Detective',
    'Crown Sentinel',
    'Mystic Vizier',
    'Silver Falcon',
    'Saffron Sage',
    'Ruby Archer',
  ];

  static const List<String> preferredAvatarIds = [
    'senapati',
    'soldier',
    'mantri',
    'thief',
    'police',
    'rajkumar',
    'iron_man',
    'batman',
    'captain_america',
    'black_panther',
  ];

  static BotPersonality defaultPersonalityForSlot(int botSlotIndex) {
    const rotation = [
      BotPersonality.analytical,
      BotPersonality.confident,
      BotPersonality.tricky,
      BotPersonality.cautious,
      BotPersonality.random,
    ];
    return rotation[botSlotIndex % rotation.length];
  }

  /// Picks a unique bot display name avoiding collisions with [usedLowercaseNames].
  static String nextUniqueName(
    int botSlotIndex,
    Set<String> usedLowercaseNames,
  ) {
    for (var offset = 0; offset < botNames.length; offset++) {
      final candidate = botNames[(botSlotIndex + offset) % botNames.length];
      if (usedLowercaseNames.add(candidate.toLowerCase())) {
        return candidate;
      }
    }
    var n = botSlotIndex + 1;
    while (true) {
      final fallback = 'Royal Bot $n';
      if (usedLowercaseNames.add(fallback.toLowerCase())) {
        return fallback;
      }
      n++;
    }
  }

  /// Picks a distinct existing character avatar avoiding [usedAvatarIds] when available.
  static AvatarItem nextAvatar(int botSlotIndex, Set<String> usedAvatarIds) {
    for (var offset = 0; offset < preferredAvatarIds.length; offset++) {
      final id =
          preferredAvatarIds[(botSlotIndex + offset) % preferredAvatarIds.length];
      if (!usedAvatarIds.contains(id)) {
        final item = AvatarCatalog.find(avatarId: id);
        if (item != null) {
          usedAvatarIds.add(id);
          return item;
        }
      }
    }
    final fallback = AvatarCatalog.defaultAvatarFor(botSlotIndex);
    usedAvatarIds.add(fallback.id);
    return fallback;
  }
}
