import 'dart:math';

import '../models/bot_models.dart';
import '../models/chit.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import 'bot_memory_service.dart';
import 'bot_strategy_service.dart';

/// Chooses validated chit picks and rank-chain guesses for AI bots without ever
/// exposing or reading third-party hidden roles.
class BotDecisionService {
  BotDecisionService({
    BotMemoryService? memoryService,
    BotStrategyService? strategyService,
    Random? random,
  })  : _memoryService = memoryService ?? const BotMemoryService(),
        _strategyService = strategyService ?? const BotStrategyService(),
        _random = random ?? Random();

  final BotMemoryService _memoryService;
  final BotStrategyService _strategyService;
  final Random _random;

  /// Picks an unpicked face-down chit index blindly (never reads `chit.role`).
  int chooseChitIndex(List<Chit> chits) {
    final availableIndices = chits
        .where((chit) => !chit.isPicked)
        .map((chit) => chit.chitIndex)
        .toList(growable: false);
    if (availableIndices.isEmpty) {
      throw StateError('No unpicked chits remain for bot selection.');
    }
    return availableIndices[_random.nextInt(availableIndices.length)];
  }

  /// Computes a natural, personality-tuned thinking duration for a bot turn.
  Duration computeThinkingDelay(
    BotDifficulty difficulty,
    BotPersonality personality,
  ) {
    final baseMs = difficulty.baseThinkingDelay.inMilliseconds;
    final adjusted = (baseMs * personality.thinkingMultiplier).round();
    final jitterMs = _random.nextInt(300) - 100;
    return Duration(milliseconds: (adjusted + jitterMs).clamp(1500, 3800));
  }

  /// Computes and validates an AI guess solely from a sanitized [BotKnowledgeView].
  BotDecision decideFromKnowledge(BotKnowledgeView view) {
    if (view.eligibleTargets.isEmpty) {
      throw StateError('No eligible targets remain for bot decision.');
    }

    final memory = _memoryService.analyze(view);
    final weights = _strategyService.scoreCandidates(
      view: view,
      memory: memory,
    );

    final selected = _selectWeightedTarget(
      targets: view.eligibleTargets,
      weights: weights,
      difficulty: view.difficulty,
      personality: view.personality,
    );

    final totalWeight = weights.values.fold<double>(0.0, (a, b) => a + b);
    final selectedWeight = weights[selected.id] ?? 1.0;
    final confidence =
        totalWeight > 0 ? (selectedWeight / totalWeight).clamp(0.0, 1.0) : 0.5;

    final known = memory.knownRoleOf(selected.id);
    final reasoningTag = known == view.targetRole
        ? 'deduced_match'
        : (memory.canPlayerHoldRole(selected.id, view.targetRole)
            ? 'plausible_candidate'
            : 'fallback_guess');

    final decision = BotDecision(
      targetPlayerId: selected.id,
      confidence: confidence,
      reasoningTag: reasoningTag,
    );

    validateDecision(view: view, decision: decision);
    return decision;
  }

  /// Builds sanitized [BotKnowledgeView] from [state] for [botPlayer] and decides.
  BotDecision decideGuess({
    required GameState state,
    required Player botPlayer,
  }) {
    if (!botPlayer.isBot) {
      throw ArgumentError('Player ${botPlayer.name} is not an AI bot.');
    }
    if (state.phase != GamePhase.rankHunt) {
      throw StateError('Bot cannot decide a guess in phase ${state.phase}.');
    }
    if (state.currentSearcherPlayerId != botPlayer.id) {
      throw StateError('Bot ${botPlayer.name} is not the active searcher.');
    }

    final knowledge = _memoryService.buildKnowledgeView(
      state: state,
      botPlayer: botPlayer,
    );
    return decideFromKnowledge(knowledge);
  }

  /// Validates that [decision] obeys all game rules before execution.
  void validateDecision({
    required BotKnowledgeView view,
    required BotDecision decision,
  }) {
    if (decision.targetPlayerId == view.botPlayerId ||
        decision.targetPlayerId == view.currentSearcherPlayerId) {
      throw StateError('Bot attempted invalid self-selection.');
    }
    if (view.confirmedRoles.containsKey(decision.targetPlayerId)) {
      throw StateError('Bot attempted to target an already-confirmed player.');
    }
    final isEligible =
        view.eligibleTargets.any((p) => p.id == decision.targetPlayerId);
    if (!isEligible) {
      throw StateError('Bot selected an ineligible target player.');
    }
  }

  Player _selectWeightedTarget({
    required List<Player> targets,
    required Map<String, double> weights,
    required BotDifficulty difficulty,
    required BotPersonality personality,
  }) {
    // Hard + Analytical picks top weight deterministically with minor exploration
    // only on ties or uncertain boards so it stays strong yet not robotic.
    if (difficulty == BotDifficulty.hard &&
        personality == BotPersonality.analytical) {
      double bestScore = -1.0;
      final tiedBest = <Player>[];
      for (final p in targets) {
        final w = weights[p.id] ?? 1.0;
        if (w > bestScore + 0.05) {
          bestScore = w;
          tiedBest
            ..clear()
            ..add(p);
        } else if ((w - bestScore).abs() <= 0.05) {
          tiedBest.add(p);
        }
      }
      if (tiedBest.isNotEmpty) {
        return tiedBest[_random.nextInt(tiedBest.length)];
      }
    }

    final total = targets.fold<double>(
      0.0,
      (sum, p) => sum + (weights[p.id] ?? 1.0),
    );
    if (total <= 0) {
      return targets[_random.nextInt(targets.length)];
    }

    var roll = _random.nextDouble() * total;
    for (final p in targets) {
      roll -= (weights[p.id] ?? 1.0);
      if (roll <= 0) {
        return p;
      }
    }
    return targets.last;
  }
}
