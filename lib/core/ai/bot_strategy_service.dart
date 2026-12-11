import '../models/bot_models.dart';
import '../models/player.dart';
import '../models/role.dart';
import 'bot_memory_service.dart';

/// Scores eligible target players using AI difficulty, personality, role context,
/// and sanitized round memory (zero access to third-party hidden roles).
class BotStrategyService {
  const BotStrategyService();

  /// Computes relative selection weights (> 0) for each player in [view.eligibleTargets].
  Map<String, double> scoreCandidates({
    required BotKnowledgeView view,
    required BotRoundMemory memory,
  }) {
    final targets = view.eligibleTargets;
    if (targets.isEmpty) {
      return const {};
    }

    final scores = <String, double>{};
    final targetRole = view.targetRole;
    final hasAnyPossibleTarget =
        targets.any((p) => memory.canPlayerHoldRole(p.id, targetRole));

    for (var i = 0; i < targets.length; i++) {
      final candidate = targets[i];
      double weight = 1.0;

      switch (view.difficulty) {
        case BotDifficulty.easy:
          weight = _scoreEasy(
            candidate: candidate,
            targetRole: targetRole,
            view: view,
            memory: memory,
          );
          break;
        case BotDifficulty.medium:
          weight = _scoreMedium(
            candidate: candidate,
            targetRole: targetRole,
            hasAnyPossibleTarget: hasAnyPossibleTarget,
            view: view,
            memory: memory,
          );
          break;
        case BotDifficulty.hard:
          weight = _scoreHard(
            candidate: candidate,
            targetRole: targetRole,
            hasAnyPossibleTarget: hasAnyPossibleTarget,
            view: view,
            memory: memory,
          );
          break;
      }

      weight *= _personalityMultiplier(
        personality: view.personality,
        candidate: candidate,
        candidateIndex: i,
        totalCandidates: targets.length,
        view: view,
        memory: memory,
      );

      scores[candidate.id] = weight.clamp(0.01, 1000.0);
    }

    return scores;
  }

  double _scoreEasy({
    required Player candidate,
    required RoleType targetRole,
    required BotKnowledgeView view,
    required BotRoundMemory memory,
  }) {
    // Easy AI: mostly random among valid targets, only mildly avoiding
    // targets who literally just swapped out of a wrong guess for targetRole.
    double score = 1.0;
    if (view.publicGuessEvents.isNotEmpty) {
      final last = view.publicGuessEvents.last;
      if (last.cardsSwapped &&
          last.searcherPlayerId == candidate.id &&
          last.targetRole == targetRole) {
        score *= 0.65;
      }
    }
    // Slight awareness if candidate's role is publicly known NOT to be targetRole
    // (still makes occasional naive mistakes on purpose).
    final known = memory.knownRoleOf(candidate.id);
    if (known != null && known != targetRole) {
      score *= 0.45;
    }
    return score;
  }

  double _scoreMedium({
    required Player candidate,
    required RoleType targetRole,
    required bool hasAnyPossibleTarget,
    required BotKnowledgeView view,
    required BotRoundMemory memory,
  }) {
    final known = memory.knownRoleOf(candidate.id);
    if (known == targetRole) {
      // Medium recognizes direct swap clues most of the time, with a slight slip chance.
      return 6.5;
    }
    if (known != null && known != targetRole) {
      return 0.14;
    }

    if (hasAnyPossibleTarget && !memory.canPlayerHoldRole(candidate.id, targetRole)) {
      return 0.18;
    }

    double score = 1.4;
    final fails = memory.failedGuessCountForTarget[candidate.id] ?? 0;
    if (fails > 0) {
      score *= (1.0 / (1.0 + fails * 0.35));
    }

    // Role-specific Police awareness when hunting the Thief.
    if (view.currentSearcherRole == RoleType.police &&
        targetRole == RoleType.thief) {
      // Players whose candidate set narrowed down are favored.
      final size = memory.possibleRolesByPlayer[candidate.id]?.length ?? 4;
      if (size <= 2) {
        score *= 1.5;
      }
    }

    return score;
  }

  double _scoreHard({
    required Player candidate,
    required RoleType targetRole,
    required bool hasAnyPossibleTarget,
    required BotKnowledgeView view,
    required BotRoundMemory memory,
  }) {
    final known = memory.knownRoleOf(candidate.id);
    if (known == targetRole) {
      // Deduced exact location of targetRole from public/self swaps.
      return 45.0;
    }
    if (known != null && known != targetRole) {
      // Known to hold a different role -> avoid unless literally forced.
      return 0.02;
    }

    if (hasAnyPossibleTarget && !memory.canPlayerHoldRole(candidate.id, targetRole)) {
      return 0.03;
    }

    final possibleCount =
        (memory.possibleRolesByPlayer[candidate.id]?.length ?? 4).clamp(1, 8);
    // Higher likelihood when candidate has fewer remaining possible roles!
    double score = 6.0 / possibleCount;

    // Slight caution when searcher holds high-value cards (Raja/Rani) and candidate
    // recently swapped ambiguously.
    final isHighRankSearcher =
        view.currentSearcherRole == RoleType.raja ||
        view.currentSearcherRole == RoleType.rani;
    final fails = memory.failedGuessCountForTarget[candidate.id] ?? 0;
    if (isHighRankSearcher && fails > 0) {
      score *= 0.85;
    }

    // Penalize candidates who were recently swapped-from when another clean candidate exists.
    if (view.currentSearcherRole == RoleType.police &&
        targetRole == RoleType.thief) {
      score *= 1.25;
    }

    return score;
  }

  double _personalityMultiplier({
    required BotPersonality personality,
    required Player candidate,
    required int candidateIndex,
    required int totalCandidates,
    required BotKnowledgeView view,
    required BotRoundMemory memory,
  }) {
    switch (personality) {
      case BotPersonality.confident:
        // Favors higher-scoring/early-seat bold targets.
        return candidate.totalScore >= view.players.first.totalScore ? 1.18 : 1.0;
      case BotPersonality.cautious:
        // Prefers targets with smaller candidate sets (safer deduction).
        final size = memory.possibleRolesByPlayer[candidate.id]?.length ?? 4;
        return size <= 2 ? 1.22 : 0.92;
      case BotPersonality.tricky:
        // Slightly boosts unexpected / high-score opponents or opposite-seat picks.
        return candidateIndex.isOdd ? 1.15 : 0.92;
      case BotPersonality.analytical:
        // Amplifies deduced probability differences without adding seat bias.
        final size = memory.possibleRolesByPlayer[candidate.id]?.length ?? 4;
        return 1.35 / size;
      case BotPersonality.random:
        // Flattens differences slightly for more unpredictable variety.
        return totalCandidates > 2 ? 0.90 + (candidateIndex % 3) * 0.08 : 1.0;
    }
  }
}
