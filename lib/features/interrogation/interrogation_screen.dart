import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/ai/bot_turn_controller.dart';
import '../../core/constants/app_assets.dart';
import '../../core/controllers/game_controller.dart';
import '../../core/models/game_state.dart';
import '../../core/models/player.dart';
import '../../core/models/role.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_scaffold.dart';
import '../../shared/widgets/royal_table_arena.dart';

/// Active rank-chain turn with character portraits, AI thinking delays,
/// optional turn timer, and suspect highlighting.
class InterrogationScreen extends StatefulWidget {
  const InterrogationScreen({super.key});

  @override
  State<InterrogationScreen> createState() => _InterrogationScreenState();
}

class _InterrogationScreenState extends State<InterrogationScreen> {
  final BotTurnController _botTurnController = BotTurnController();
  Timer? _countdownTimer;
  Timer? _accusationLockTimer;
  String? _selectedPlayerId;
  String? _activeTurnKey;
  int? _remainingSeconds;
  bool _isSubmitting = false;
  bool _botLockingTarget = false;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _accusationLockTimer?.cancel();
    _botTurnController.dispose();
    super.dispose();
  }

  void _syncTurnLifecycle(
    GameController controller,
    GameState state,
    Player? searcher,
    RoleType? targetRole,
  ) {
    if (state.phase != GamePhase.rankHunt ||
        searcher == null ||
        targetRole == null ||
        _isSubmitting) {
      return;
    }

    final turnKey =
        'hunt_r${state.roundNumber}_g${state.guessHistory.length}_${searcher.id}_${targetRole.name}';
    if (_activeTurnKey == turnKey) {
      return;
    }

    _activeTurnKey = turnKey;
    _botLockingTarget = false;
    _accusationLockTimer?.cancel();
    _countdownTimer?.cancel();

    final configuredTimer = state.turnTimerSeconds;
    _remainingSeconds = configuredTimer;
    if (configuredTimer != null && configuredTimer > 0) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || _isSubmitting) {
          timer.cancel();
          return;
        }
        final next = (_remainingSeconds ?? 1) - 1;
        setState(() => _remainingSeconds = next.clamp(0, configuredTimer));
        if (next <= 0) {
          timer.cancel();
          _handleTurnTimeout(controller);
        }
      });
    }

    if (searcher.isBot) {
      final delay = controller.thinkingDelayForBot(searcher);
      _botTurnController.scheduleTurn(
        turnKey: turnKey,
        delay: delay,
        action: () async {
          if (!mounted || _isSubmitting) return;
          final latest = controller.state;
          if (latest.phase != GamePhase.rankHunt ||
              latest.currentSearcherPlayerId != searcher.id) {
            return;
          }

          final preview = controller.previewBotGuessDecision();
          if (preview == null) return;

          setState(() {
            _selectedPlayerId = preview.targetPlayerId;
            _botLockingTarget = true;
          });

          // Brief highlight animation so humans can see who the bot is accusing.
          _accusationLockTimer?.cancel();
          _accusationLockTimer = Timer(const Duration(milliseconds: 1100), () {
            if (!mounted || _isSubmitting) return;
            _isSubmitting = true;
            _countdownTimer?.cancel();
            controller.executeBotGuessTurn(
              preferredTargetId: preview.targetPlayerId,
            );
            if (mounted) {
              Navigator.pushReplacementNamed(context, AppRoutes.roleReveal);
            }
          });
        },
      );
    }
  }

  void _handleTurnTimeout(GameController controller) {
    if (_isSubmitting) return;
    _isSubmitting = true;
    _botTurnController.cancelPending();
    _accusationLockTimer?.cancel();
    controller.submitTimeoutFallbackGuess();
    if (mounted) {
      Navigator.pushReplacementNamed(context, AppRoutes.roleReveal);
    }
  }

  String _formatTimer(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final state = controller.state;
    final searcher = state.currentSearcherPlayer;
    final searcherRole = state.currentSearcherRole;
    final targetRole = state.targetRole;
    final targets = controller.eligibleTargets();

    _syncTurnLifecycle(controller, state, searcher, targetRole);

    if (searcher == null || searcherRole == null || targetRole == null) {
      return const RoyalScaffold(
        title: 'Royal Hunt',
        showBackButton: false,
        scene: PalaceScene.interrogationHall,
        body: Center(child: Text('Waiting for active hunt state.')),
      );
    }

    final targetDef = RoleCatalog.of(targetRole);
    final isBotTurn = searcher.isBot;

    return RoyalScaffold(
      title: state.targetRounds > 1
          ? 'Round ${state.roundNumber} of ${state.targetRounds} • Royal Hunt'
          : 'Round ${state.roundNumber} • Royal Hunt',
      showBackButton: false,
      scene: PalaceScene.interrogationHall,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_remainingSeconds != null) ...[
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                key: const ValueKey('local_turn_timer_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _remainingSeconds! <= 10
                      ? RoyalTheme.crimsonAlert.withValues(alpha: 0.25)
                      : Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _remainingSeconds! <= 10
                        ? RoyalTheme.crimsonAlert
                        : RoyalTheme.brightGold,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timer_rounded,
                      size: 14,
                      color: _remainingSeconds! <= 10
                          ? RoyalTheme.crimsonAlert
                          : RoyalTheme.brightGold,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatTimer(_remainingSeconds!),
                      style: TextStyle(
                        color: _remainingSeconds! <= 10
                            ? RoyalTheme.crimsonAlert
                            : RoyalTheme.brightGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
          ],
          const SizedBox(height: 8),
          Expanded(
            child: RoyalTableArena(
              targetRole: targetRole,
              roundNumber: state.roundNumber,
              selectedSeatId: _selectedPlayerId,
              canSelect: !isBotTurn && !_isSubmitting,
              hideLocalSecretRole: true,
              seatKeyBuilder: (seat) => ValueKey('target_${seat.id}'),
              onSelectSeat: (seat) {
                controller.playUiClick();
                setState(() {
                  _selectedPlayerId = seat.id;
                });
              },
              seats: state.players
                  .map(
                    (p) => RoyalTableSeat(
                      id: p.id,
                      displayName: p.name,
                      seatIndex: p.seatIndex,
                      avatarId: p.avatarId,
                      avatarRole: p.avatarRole,
                      score: p.totalScore,
                      isBot: p.isBot,
                      isCurrentSearcher: p.id == searcher.id,
                      isLocalPlayer: false,
                      isEligibleTarget: targets.any((t) => t.id == p.id),
                      confirmedRole: state.confirmedPlayerIds.contains(p.id)
                          ? state.assignments[p.id]
                          : null,
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
          const SizedBox(height: 10),
          if (!isBotTurn)
            RoyalPrimaryButton(
              label: 'Confirm ${targetDef.displayName} Guess',
              icon: Icons.gavel_rounded,
              onPressed: (_selectedPlayerId == null || _isSubmitting)
                  ? null
                  : () {
                      setState(() => _isSubmitting = true);
                      _countdownTimer?.cancel();
                      controller.submitGuess(_selectedPlayerId!);
                      Navigator.pushReplacementNamed(
                        context,
                        AppRoutes.roleReveal,
                      );
                    },
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  _botLockingTarget
                      ? '${searcher.name} has locked in an accusation...'
                      : 'Waiting for ${searcher.name} (AI)...',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RoyalTheme.brightGold,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
