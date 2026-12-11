import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/controllers/game_controller.dart';
import '../../core/models/game_state.dart';
import '../../core/models/player.dart';
import '../../core/models/role.dart';
import '../../shared/widgets/role_badge.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';
import '../../shared/widgets/royal_table_arena.dart';

/// Dramatic Stage 2 reveal & card-swap feedback with animated card backside swapping
/// and interactive 3D card flipping to check newly received secret roles.
class RoleRevealScreen extends StatefulWidget {
  const RoleRevealScreen({super.key});

  @override
  State<RoleRevealScreen> createState() => _RoleRevealScreenState();
}

class _RoleRevealScreenState extends State<RoleRevealScreen> {
  Timer? _autoContinueTimer;
  bool _readyToReveal = false;
  bool _revealRequested = false;
  bool _hasRevealed = false;
  bool _isContinuing = false;
  String? _activeGuessKey;

  @override
  void dispose() {
    _autoContinueTimer?.cancel();
    super.dispose();
  }

  void _scheduleAutoContinue(
    GameController controller,
    String guessKey,
    Duration delay,
  ) {
    if (_isContinuing || _autoContinueTimer != null) return;
    _autoContinueTimer = Timer(delay, () {
      _autoContinueTimer = null;
      if (!mounted ||
          _isContinuing ||
          _activeGuessKey != guessKey ||
          controller.state.phase != GamePhase.guessFeedback) {
        return;
      }
      _isContinuing = true;
      controller.continueAfterFeedback();
      if (!mounted) return;
      if (controller.state.phase == GamePhase.roundResult) {
        Navigator.pushReplacementNamed(context, AppRoutes.roundResult);
      } else {
        Navigator.pushReplacementNamed(context, AppRoutes.interrogation);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final state = controller.state;
    final guess = state.latestGuess;

    if (guess == null) {
      return const RoyalScaffold(
        title: 'Guess Result',
        showBackButton: false,
        scene: PalaceScene.royalCourtReveal,
        body: Center(child: Text('No guess recorded.')),
      );
    }

    final guessKey =
        '${state.roundNumber}_${guess.searcherPlayerId}_${guess.guessedPlayerId}_${guess.cardsSwapped}';
    if (_activeGuessKey != guessKey) {
      _autoContinueTimer?.cancel();
      _autoContinueTimer = null;
      _activeGuessKey = guessKey;
      _readyToReveal = false;
      _revealRequested = false;
      _hasRevealed = false;
      _isContinuing = false;
    }

    final searcher = state.playerById(guess.searcherPlayerId) ??
        Player(id: guess.searcherPlayerId, name: 'Searcher', seatIndex: 0);
    final guessedPlayer = state.playerById(guess.guessedPlayerId) ??
        Player(id: guess.guessedPlayerId, name: 'Guessed Player', seatIndex: 1);
    final targetRoleDef = RoleCatalog.of(guess.targetRole);

    final isRoundFinalCatch =
        guess.isCorrect && guess.nextTargetRole == null;
    final nextSearcher = state.currentSearcherPlayer;
    final humanViewer = !guess.cardsSwapped
        ? null
        : !searcher.isBot
            ? searcher
            : (state.humanPlayerCount == 1 && !guessedPlayer.isBot)
                ? guessedPlayer
                : null;
    final requiresHumanReveal = guess.cardsSwapped && humanViewer != null;
    final viewerNewRole = humanViewer == null
        ? null
        : (humanViewer.id == searcher.id
            ? guess.actualGuessedRole
            : state.assignments[humanViewer.id]);
    final canContinue = !guess.cardsSwapped ||
        (requiresHumanReveal ? _hasRevealed : _readyToReveal);
    if (!guess.cardsSwapped) {
      _scheduleAutoContinue(
        controller,
        guessKey,
        const Duration(milliseconds: 2200),
      );
    } else if (!requiresHumanReveal && _readyToReveal) {
      _scheduleAutoContinue(
        controller,
        guessKey,
        const Duration(milliseconds: 1400),
      );
    } else if (requiresHumanReveal && _hasRevealed) {
      _scheduleAutoContinue(
        controller,
        guessKey,
        const Duration(milliseconds: 1800),
      );
    }
    final statusLabel = !canContinue
        ? 'Swapping Chits...'
        : isRoundFinalCatch
            ? 'Opening Round Results...'
            : (nextSearcher != null
                ? 'Continuing to ${nextSearcher.name}\'s Turn...'
                : 'Continuing...');

    return RoyalScaffold(
      title: state.targetRounds > 1
          ? 'Round ${state.roundNumber} of ${state.targetRounds} • Verdict'
          : 'Round ${state.roundNumber} • Verdict',
      showBackButton: false,
      scene: PalaceScene.royalCourtReveal,
      body: Stack(
        children: [
          Column(
            children: [
              if (!guess.cardsSwapped)
                Expanded(
                  child: ListView(
                    children: [
                      // Correct Guess Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.38),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: RoyalTheme.emeraldSuccess.withValues(alpha: 0.70),
                            width: 1.4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 14,
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            RoyalCharacterPortrait(
                              role: guessedPlayer.avatarRole ??
                                  guess.targetRole,
                              avatarId: guessedPlayer.avatarId,
                              size: 96,
                              isHighlighted: true,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              isRoundFinalCatch
                                  ? 'THIEF CAUGHT!'
                                  : '${targetRoleDef.displayName.toUpperCase()} FOUND!',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: RoyalTheme.emeraldSuccess,
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${guessedPlayer.name} is indeed the ${targetRoleDef.displayName}!',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: RoyalTheme.creamText,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            RoleBadge(role: guess.targetRole),
                            if (!isRoundFinalCatch && guess.nextTargetRole != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                '${guessedPlayer.name} now searches for the ${RoleCatalog.of(guess.nextTargetRole!).displayName}.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: RoyalTheme.mutedLavender,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                // Wrong Guess Banner
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: RoyalTheme.crimsonAlert.withValues(alpha: 0.70),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.cancel_rounded,
                            color: RoyalTheme.crimsonAlert,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'WRONG GUESS — CARDS SWAPPED!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: RoyalTheme.crimsonAlert,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${guessedPlayer.name} is NOT the ${targetRoleDef.displayName}!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: RoyalTheme.creamText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Card Swap & Reveal animated directly over the Royal Table
                Expanded(
                  child: RoyalTableArena(
                    targetRole: guess.nextTargetRole ?? guess.targetRole,
                    roundNumber: state.roundNumber,
                    canSelect: false,
                    hideLocalSecretRole: true,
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
                            isCurrentSearcher: p.id == guess.searcherPlayerId,
                            isLocalPlayer: false,
                            confirmedRole:
                                state.confirmedPlayerIds.contains(p.id)
                                    ? state.assignments[p.id]
                                    : null,
                          ),
                        )
                        .toList(growable: false),
                    swapSpec: RoyalTableSwapSpec(
                      overlayKey: ValueKey('reveal_swap_$guessKey'),
                      searcherPlayerId: guess.searcherPlayerId,
                      guessedPlayerId: guess.guessedPlayerId,
                      viewerPlayerId:
                          humanViewer?.id ?? guess.searcherPlayerId,
                      revealedNewRole: viewerNewRole,
                      allowFlipReveal: requiresHumanReveal,
                      revealRequested: _revealRequested,
                      sealedMessage: requiresHumanReveal
                          ? null
                          : 'Secret card stays sealed for AI privacy.',
                      onReadyToReveal: () {
                        if (mounted && !_readyToReveal) {
                          setState(() => _readyToReveal = true);
                        }
                      },
                      onCardRevealed: () {
                        if (mounted && !_hasRevealed) {
                          setState(() => _hasRevealed = true);
                        }
                      },
                      onSwapSound: controller.playShuffleSfx,
                      onFlipSound: controller.playCardFlipSfx,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (requiresHumanReveal && !_hasRevealed)
                RoyalPrimaryButton(
                  key: const ValueKey('reveal_swapped_card_button'),
                  label: _readyToReveal
                      ? 'Reveal My New Card'
                      : 'Swapping Chits...',
                  icon: Icons.visibility_rounded,
                  onPressed: _readyToReveal
                      ? () {
                          controller.playUiClick();
                          setState(() {
                            _revealRequested = true;
                          });
                        }
                      : null,
                )
              else
                Container(
                  key: const ValueKey('verdict_auto_continue_banner'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: RoyalTheme.royalGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 16,
                        color: RoyalTheme.brightGold,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          statusLabel,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: RoyalTheme.brightGold,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
