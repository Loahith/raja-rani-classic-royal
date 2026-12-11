import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/ai/bot_turn_controller.dart';
import '../../core/constants/app_assets.dart';
import '../../core/controllers/game_controller.dart';
import '../../core/models/bot_models.dart';
import '../../core/models/game_state.dart';
import '../../core/models/role.dart';
import '../../shared/widgets/bot_badge.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_chit_card.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Handles private seat-order chit picking with royal throne room atmosphere,
/// ornate cartouche plaques, crown badges, luxury ivory-gold buttons, and AI bot turns.
class ChitSelectionScreen extends StatefulWidget {
  const ChitSelectionScreen({super.key});

  @override
  State<ChitSelectionScreen> createState() => _ChitSelectionScreenState();
}

class _ChitSelectionScreenState extends State<ChitSelectionScreen> {
  final BotTurnController _botTurnController = BotTurnController();

  @override
  void dispose() {
    _botTurnController.dispose();
    super.dispose();
  }

  void _syncAutomatedStep(GameController controller, GameState state) {
    if (state.phase != GamePhase.chitSelection) {
      _botTurnController.cancelPending();
      return;
    }

    final currentPicker = state.currentPicker;
    if (currentPicker == null) return;

    if (currentPicker.isBot) {
      final turnKey =
          'chit_r${state.roundNumber}_i${state.currentPickerIndex}_${currentPicker.id}';
      _botTurnController.scheduleTurn(
        turnKey: turnKey,
        delay: const Duration(milliseconds: 1250),
        action: () async {
          if (!mounted) return;
          final latest = controller.state;
          if (latest.phase == GamePhase.chitSelection &&
              latest.currentPicker?.id == currentPicker.id) {
            controller.performBotChitTurn();
          }
        },
      );
      return;
    }

    // In 1-human vs AI mode, skip Pass & Play handoff screen automatically.
    if (state.humanPlayerCount == 1 &&
        state.chitTurnStage == ChitTurnStage.awaitingPrivacyHandoff) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final latest = controller.state;
        if (latest.phase == GamePhase.chitSelection &&
            latest.currentPicker?.id == currentPicker.id &&
            latest.chitTurnStage == ChitTurnStage.awaitingPrivacyHandoff) {
          controller.beginChitPicking();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final state = controller.state;

    _syncAutomatedStep(controller, state);

    return RoyalScaffold(
      showBackButton: false,
      scene: PalaceScene.chitSelectionRoom,
      scrimOpacity: 0.10,
      body: Column(
        children: [
          _RoyalHeaderPlaque(
            title: state.targetRounds > 1
                ? 'Round ${state.roundNumber} of ${state.targetRounds} • Secret Chits'
                : 'Round ${state.roundNumber} • Secret Chits',
          ),
          const SizedBox(height: 14),
          _PlayerProgressStrip(state: state),
          const SizedBox(height: 14),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: _buildPhaseContent(context, controller, state),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseContent(
    BuildContext context,
    GameController controller,
    GameState state,
  ) {
    if (state.phase == GamePhase.kingReveal) {
      final king = state.kingPlayer;
      return _KingPublicRevealView(
        key: const ValueKey('king_reveal_view'),
        kingName: king?.name ?? 'Raja',
        kingAvatarRole: king?.avatarRole ?? RoleType.raja,
        kingAvatarId: king?.avatarId,
        kingIsBot: king?.isBot ?? false,
        kingBotProfile: king?.botProfile,
        onProceed: () {
          controller.beginRankHunt();
          Navigator.pushReplacementNamed(context, AppRoutes.interrogation);
        },
      );
    }

    final currentPicker = state.currentPicker;
    if (currentPicker == null) {
      return const Center(child: CircularProgressIndicator());
    }

    // Never show human privacy handoff or role reveal cards for AI bots!
    if (currentPicker.isBot) {
      return _BotPickingChitView(
        key: ValueKey('bot_pick_${currentPicker.id}_${state.currentPickerIndex}'),
        botName: currentPicker.name,
        seatNumber: currentPicker.seatIndex + 1,
        avatarRole: currentPicker.avatarRole ?? RoleType.senapati,
        avatarId: currentPicker.avatarId,
        botProfile: currentPicker.botProfile,
      );
    }

    switch (state.chitTurnStage) {
      case ChitTurnStage.awaitingPrivacyHandoff:
        return _PrivacyHandoffView(
          key: ValueKey('handoff_${currentPicker.id}'),
          playerName: currentPicker.name,
          seatNumber: currentPicker.seatIndex + 1,
          avatarRole: currentPicker.avatarRole ?? RoleType.raja,
          avatarId: currentPicker.avatarId,
          onReady: controller.beginChitPicking,
        );

      case ChitTurnStage.selectingChit:
        return _ChitGridView(
          key: ValueKey('pick_${currentPicker.id}'),
          playerName: currentPicker.name,
          state: state,
          onPickChit: controller.pickChit,
        );

      case ChitTurnStage.chitPickedFaceDown:
        return _ChitFlipStageView(
          key: ValueKey('facedown_${currentPicker.id}'),
          playerName: currentPicker.name,
          chitNumber: (state.activePickedChit?.chitIndex ?? 0) + 1,
          role: state.assignments[currentPicker.id] ?? RoleType.raja,
          isRevealed: false,
          onPrimaryAction: controller.revealCurrentChit,
        );

      case ChitTurnStage.roleRevealedPrivately:
        final role = state.assignments[currentPicker.id];
        if (role == null) {
          return const Center(child: Text('Role unavailable.'));
        }
        return _ChitFlipStageView(
          key: ValueKey('reveal_${currentPicker.id}'),
          playerName: currentPicker.name,
          chitNumber: (state.activePickedChit?.chitIndex ?? 0) + 1,
          role: role,
          isRevealed: true,
          onPrimaryAction: controller.confirmCurrentChit,
        );

      case ChitTurnStage.phaseComplete:
        return const SizedBox.shrink();
    }
  }
}

/// Ornate royal cartouche header plaque with crown topper and gold filigree lines.
class _RoyalHeaderPlaque extends StatelessWidget {
  const _RoyalHeaderPlaque({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 460;
        final lineWidth = isCompact ? 16.0 : 42.0;

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Left flourish line
            Container(
              width: lineWidth,
              height: 1.6,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.transparent, Color(0xFFFFD54F)],
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.diamond_rounded,
              size: 11,
              color: Color(0xFFFFD54F),
            ),
            const SizedBox(width: 8),

            // Center Plaque with Crown Topper
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 8,
                  ),
                  decoration: ShapeDecoration(
                    shape: const StadiumBorder(
                      side: BorderSide(
                        color: Color(0xFFDFAB3F),
                        width: 2.0,
                      ),
                    ),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFF2C0B38),
                        Color(0xFF14021C),
                      ],
                    ),
                    shadows: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.50),
                        blurRadius: 14,
                        offset: const Offset(0, 3),
                      ),
                      BoxShadow(
                        color: RoyalTheme.brightGold.withValues(alpha: 0.28),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '✦',
                        style: TextStyle(
                          color: Color(0xFFFFD54F),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          color: Color(0xFFFFF0A8),
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Georgia',
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '✦',
                        style: TextStyle(
                          color: Color(0xFFFFD54F),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const Positioned(
                  top: -2,
                  child: _RoyalCrown(width: 32, height: 20),
                ),
              ],
            ),

            const SizedBox(width: 8),
            const Icon(
              Icons.diamond_rounded,
              size: 11,
              color: Color(0xFFFFD54F),
            ),
            const SizedBox(width: 4),
            // Right flourish line
            Container(
              width: lineWidth,
              height: 1.6,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFFFD54F), Colors.transparent],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Centered royal player progress strip matching Image 2 reference,
/// with automatic smooth scrolling to the active player's turn.
class _PlayerProgressStrip extends StatefulWidget {
  const _PlayerProgressStrip({required this.state});

  final GameState state;

  @override
  State<_PlayerProgressStrip> createState() => _PlayerProgressStripState();
}

class _PlayerProgressStripState extends State<_PlayerProgressStrip> {
  late final ScrollController _scrollController;
  final List<GlobalKey> _itemKeys = [];

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _syncKeys(widget.state.players.length);
    _scrollToActive(animate: false);
  }

  @override
  void didUpdateWidget(covariant _PlayerProgressStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncKeys(widget.state.players.length);
    if (oldWidget.state.currentPickerIndex != widget.state.currentPickerIndex ||
        oldWidget.state.phase != widget.state.phase ||
        oldWidget.state.chitTurnStage != widget.state.chitTurnStage) {
      _scrollToActive(animate: true);
    }
  }

  void _syncKeys(int count) {
    while (_itemKeys.length < count) {
      _itemKeys.add(GlobalKey());
    }
    while (_itemKeys.length > count) {
      _itemKeys.removeLast();
    }
  }

  void _scrollToActive({required bool animate}) {
    final activeIndex = widget.state.currentPickerIndex;
    if (activeIndex < 0 || activeIndex >= _itemKeys.length) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetContext = _itemKeys[activeIndex].currentContext;
      if (targetContext != null) {
        Scrollable.ensureVisible(
          targetContext,
          alignment: 0.5,
          duration: animate ? const Duration(milliseconds: 380) : Duration.zero,
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      physics: const BouncingScrollPhysics(),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.state.players.length, (index) {
            final player = widget.state.players[index];
            final hasPicked = widget.state.assignments.containsKey(player.id) &&
                index < widget.state.currentPickerIndex;
            final isCurrent = widget.state.phase == GamePhase.chitSelection &&
                index == widget.state.currentPickerIndex;

            return Padding(
              key: _itemKeys[index],
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: ShapeDecoration(
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: isCurrent
                          ? const Color(0xFFFFF8D6)
                          : (hasPicked
                              ? const Color(0xFF10B981)
                              : Colors.white.withValues(alpha: 0.28)),
                      width: isCurrent ? 1.5 : 1.0,
                    ),
                  ),
                  gradient: isCurrent
                      ? const LinearGradient(
                          colors: [
                            Color(0xFFFFDF72),
                            Color(0xFFF0B733),
                          ],
                        )
                      : null,
                  color: isCurrent
                      ? null
                      : (hasPicked
                          ? const Color(0x3310B981)
                          : Colors.black.withValues(alpha: 0.45)),
                  shadows: isCurrent
                      ? [
                          const BoxShadow(
                            color: Color(0x88FFD54F),
                            blurRadius: 16,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (player.isBot) ...[
                      Icon(
                        Icons.smart_toy_rounded,
                        size: 13,
                        color: isCurrent
                            ? const Color(0xFF240B46)
                            : RoyalTheme.brightGold,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      player.name,
                      style: TextStyle(
                        color: isCurrent
                            ? const Color(0xFF240B46)
                            : const Color(0xFFFFF8E7),
                        fontWeight: isCurrent
                            ? FontWeight.w800
                            : FontWeight.w600,
                        fontSize: 13.5,
                        fontFamily: 'Georgia',
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

/// Centerpiece handoff card matching Image 2 reference with crown topper,
/// illuminated radiant gold halo, seat badge, and ivory-gold stadium button.
class _PrivacyHandoffView extends StatelessWidget {
  const _PrivacyHandoffView({
    super.key,
    required this.playerName,
    required this.seatNumber,
    required this.avatarRole,
    this.avatarId,
    required this.onReady,
  });

  final String playerName;
  final int seatNumber;
  final RoleType avatarRole;
  final String? avatarId;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    // Main luxury card container
                    Container(
                      margin: const EdgeInsets.only(top: 20),
                      padding: const EdgeInsets.fromLTRB(26, 28, 26, 26),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFF2D0D3A),
                            Color(0xFF15021F),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFDFAB3F),
                          width: 2.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.65),
                            blurRadius: 32,
                            offset: const Offset(0, 10),
                          ),
                          const BoxShadow(
                            color: Color(0x33FFD54F),
                            blurRadius: 26,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Radiant glowing character portrait
                          Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x88FFD54F),
                                  blurRadius: 24,
                                  spreadRadius: 3,
                                ),
                              ],
                            ),
                            child: RoyalCharacterPortrait(
                              role: avatarRole,
                              avatarId: avatarId,
                              size: 104,
                              isHighlighted: true,
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Golden Seat Badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 5,
                            ),
                            decoration: const ShapeDecoration(
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: Color(0xFFFFF0A8),
                                  width: 1.2,
                                ),
                              ),
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xFFFFE898),
                                  Color(0xFFE2B242),
                                ],
                              ),
                            ),
                            child: Text(
                              '♦  SEAT $seatNumber  ♦',
                              style: const TextStyle(
                                color: Color(0xFF2A083D),
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Elegant serif instruction
                          const Text(
                            'Pass the phone to',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFF0E4C3),
                              fontSize: 19,
                              fontWeight: FontWeight.w500,
                              fontFamily: 'Georgia',
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),

                          // Large bold player name
                          Text(
                            playerName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFFFF0A8),
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'Georgia',
                              letterSpacing: 0.6,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Subtle ornamental bottom floret
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 28,
                                height: 1.2,
                                color: const Color(0xFFD49E28).withValues(alpha: 0.6),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.diamond_rounded,
                                size: 10,
                                color: Color(0xFFD49E28),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 28,
                                height: 1.2,
                                color: const Color(0xFFD49E28).withValues(alpha: 0.6),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Golden Crown perched on top center
                    const Positioned(
                      top: 4,
                      child: _RoyalCrown(width: 44, height: 28),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Bottom luxury ivory-gold action button
        _RoyalIvoryPillButton(
          label: 'I am $playerName – Ready',
          leadingIcon: Icons.person,
          showCheckmark: true,
          onPressed: onReady,
        ),
      ],
    );
  }
}

/// Folded chit grid for active player to pick their secret role.
class _ChitGridView extends StatelessWidget {
  const _ChitGridView({
    super.key,
    required this.playerName,
    required this.state,
    required this.onPickChit,
  });

  final String playerName;
  final GameState state;
  final ValueChanged<int> onPickChit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          "$playerName's Turn to Pick",
          style: const TextStyle(
            color: RoyalTheme.royalGold,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            fontFamily: 'Georgia',
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: GridView.builder(
            itemCount: state.chits.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: state.chits.length <= 4 ? 2 : 3,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.60,
            ),
            itemBuilder: (context, index) {
              final chit = state.chits[index];
              return FoldedChitTile(
                chitIndex: chit.chitIndex,
                isTaken: chit.isPicked,
                isSelected: false,
                onTap: () => onPickChit(chit.chitIndex),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Flip reveal stage view displaying the royal card backside and frontface.
class _ChitFlipStageView extends StatelessWidget {
  const _ChitFlipStageView({
    super.key,
    required this.playerName,
    required this.chitNumber,
    required this.role,
    required this.isRevealed,
    required this.onPrimaryAction,
  });

  final String playerName;
  final int chitNumber;
  final RoleType role;
  final bool isRevealed;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final frontCard = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 196,
          height: 351,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: RoyalTheme.brightGold, width: 2.4),
            boxShadow: [
              BoxShadow(
                color: RoyalTheme.brightGold.withValues(alpha: 0.38),
                blurRadius: 20,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.asset(
              AppAssets.cardBackArtwork,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                decoration: const BoxDecoration(gradient: RoyalTheme.goldGradient),
                child: const Center(
                  child: Icon(
                    Icons.verified_user_rounded,
                    color: RoyalTheme.deepPurple,
                    size: 44,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '$playerName selected Chit #$chitNumber',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: RoyalTheme.creamText,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            fontFamily: 'Georgia',
          ),
        ),
      ],
    );

    final backCard = RoyalRoleCard(
      role: role,
      playerName: playerName,
    );

    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: GestureDetector(
                onTap: onPrimaryAction,
                child: FlipRevealChitCard(
                  isRevealed: isRevealed,
                  front: frontCard,
                  back: backCard,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _RoyalIvoryPillButton(
          label: isRevealed ? 'Continue (Hide Role)' : 'Reveal My Role',
          leadingIcon: isRevealed
              ? Icons.visibility_off_rounded
              : Icons.visibility_rounded,
          showCheckmark: isRevealed,
          onPressed: onPrimaryAction,
        ),
      ],
    );
  }
}

/// Animated privacy-safe view while an AI bot selects a sealed secret chit.
class _BotPickingChitView extends StatelessWidget {
  const _BotPickingChitView({
    super.key,
    required this.botName,
    required this.seatNumber,
    required this.avatarRole,
    this.avatarId,
    this.botProfile,
  });

  final String botName;
  final int seatNumber;
  final RoleType avatarRole;
  final String? avatarId;
  final BotProfile? botProfile;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: Container(
            key: const ValueKey('bot_chit_picking_card'),
            padding: const EdgeInsets.fromLTRB(26, 26, 26, 24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF2D0D3A),
                  Color(0xFF15021F),
                ],
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: const Color(0xFFDFAB3F),
                width: 2.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.65),
                  blurRadius: 30,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RoyalCharacterPortrait(
                  role: avatarRole,
                  avatarId: avatarId,
                  size: 96,
                  isHighlighted: true,
                ),
                const SizedBox(height: 12),
                BotBadge(profile: botProfile),
                const SizedBox(height: 10),
                Text(
                  '$botName (Seat $seatNumber)',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RoyalTheme.brightGold,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Georgia',
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Selecting a sealed secret chit...',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: RoyalTheme.creamText,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 18),
                const SizedBox(
                  width: 30,
                  height: 30,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: RoyalTheme.royalGold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Public King (Raja) reveal view announced publicly before the hunt begins.
class _KingPublicRevealView extends StatelessWidget {
  const _KingPublicRevealView({
    super.key,
    required this.kingName,
    required this.kingAvatarRole,
    this.kingAvatarId,
    this.kingIsBot = false,
    this.kingBotProfile,
    required this.onProceed,
  });

  final String kingName;
  final RoleType kingAvatarRole;
  final String? kingAvatarId;
  final bool kingIsBot;
  final BotProfile? kingBotProfile;
  final VoidCallback onProceed;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 20),
                      padding: const EdgeInsets.fromLTRB(26, 28, 26, 26),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFF2D0D3A),
                            Color(0xFF15021F),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: const Color(0xFFDFAB3F),
                          width: 2.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.65),
                            blurRadius: 32,
                            offset: const Offset(0, 10),
                          ),
                          const BoxShadow(
                            color: Color(0x33FFD54F),
                            blurRadius: 26,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0x88FFD54F),
                                      blurRadius: 24,
                                      spreadRadius: 3,
                                    ),
                                  ],
                                ),
                                child: RoyalCharacterPortrait(
                                  role: kingAvatarRole,
                                  avatarId: kingAvatarId,
                                  size: 104,
                                  isHighlighted: true,
                                ),
                              ),
                              if (CustomCardScope.maybeOf(context)
                                      ?.activePortraitForRole(RoleType.raja) !=
                                  null) ...[
                                const SizedBox(width: 14),
                                const RoyalRoleCardThumbnail(
                                  role: RoleType.raja,
                                  width: 56,
                                  height: 100,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'THE ROYAL KING (RAJA) IS',
                            style: TextStyle(
                              color: RoyalTheme.royalGold,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            kingName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: RoyalTheme.creamText,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'Georgia',
                            ),
                          ),
                          if (kingIsBot) ...[
                            const SizedBox(height: 10),
                            BotBadge(profile: kingBotProfile),
                          ],
                        ],
                      ),
                    ),
                    const Positioned(
                      top: 4,
                      child: _RoyalCrown(width: 44, height: 28),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _RoyalIvoryPillButton(
          label: 'Start Royal Hunt',
          leadingIcon: Icons.search_rounded,
          showCheckmark: true,
          onPressed: onProceed,
        ),
      ],
    );
  }
}

/// Luxury ivory-gold stadium pill button matching Image 2 reference.
class _RoyalIvoryPillButton extends StatefulWidget {
  const _RoyalIvoryPillButton({
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.showCheckmark = false,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? leadingIcon;
  final bool showCheckmark;

  @override
  State<_RoyalIvoryPillButton> createState() => _RoyalIvoryPillButtonState();
}

class _RoyalIvoryPillButtonState extends State<_RoyalIvoryPillButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _isPressed ? 0.97 : (_isHovered ? 1.015 : 1.0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: () {
          GameScope.of(context).playUiClick();
          widget.onPressed();
        },
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFFFF9E4),
                      Color(0xFFFDEBB2),
                      Color(0xFFE8C67E),
                    ],
                  ),
                  shadows: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 16,
                      offset: const Offset(0, 5),
                    ),
                    if (_isHovered)
                      const BoxShadow(
                        color: Color(0x66FFD54F),
                        blurRadius: 18,
                        spreadRadius: 1.5,
                      ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(2.2),
                  child: DecoratedBox(
                    decoration: const ShapeDecoration(
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: Color(0xFFD49E28),
                          width: 1.6,
                        ),
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xFFFFF9E6),
                          Color(0xFFFCE9B2),
                          Color(0xFFECCB87),
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.leadingIcon != null) ...[
                            Icon(
                              widget.leadingIcon,
                              color: const Color(0xFF240B46),
                              size: 22,
                            ),
                            const SizedBox(width: 12),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF240B46),
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'Georgia',
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                          if (widget.showCheckmark) ...[
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.all(2.5),
                              decoration: const BoxDecoration(
                                color: Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom painted 5-point royal crown with 3D gradient, jewels, and base band.
class _RoyalCrown extends StatelessWidget {
  const _RoyalCrown({this.width = 44, this.height = 28});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: const _RoyalCrownPainter(),
    );
  }
}

class _RoyalCrownPainter extends CustomPainter {
  const _RoyalCrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final rect = Rect.fromLTWH(0, 0, w, h);
    final goldShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFFFFF7D6),
        Color(0xFFFFD54F),
        Color(0xFFE5A620),
        Color(0xFF9F640C),
      ],
    ).createShader(rect);

    final crownPaint = Paint()
      ..shader = goldShader
      ..style = PaintingStyle.fill;

    // 5-point crown contour path
    final path = Path()
      ..moveTo(w * 0.08, h * 0.88)
      ..lineTo(0, h * 0.28)
      ..lineTo(w * 0.26, h * 0.54)
      ..lineTo(w * 0.50, 0)
      ..lineTo(w * 0.74, h * 0.54)
      ..lineTo(w, h * 0.28)
      ..lineTo(w * 0.92, h * 0.88)
      ..close();

    canvas.drawPath(path, crownPaint);

    // Crown base band
    final bandRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.05, h * 0.80, w * 0.90, h * 0.20),
      const Radius.circular(3),
    );
    final bandPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFFFF0A8), Color(0xFFD49E28), Color(0xFF8B5308)],
      ).createShader(bandRect.outerRect);
    canvas.drawRRect(bandRect, bandPaint);

    // Jewels on the 5 tips
    final jewelPaint = Paint()..color = const Color(0xFFFFFDF0);
    final rubyPaint = Paint()..color = const Color(0xFFE53935);
    final emeraldPaint = Paint()..color = const Color(0xFF10B981);

    canvas.drawCircle(Offset(0, h * 0.28), 2.8, jewelPaint);
    canvas.drawCircle(Offset(w * 0.26, h * 0.54), 2.2, rubyPaint);
    canvas.drawCircle(Offset(w * 0.50, 0), 3.6, jewelPaint);
    canvas.drawCircle(Offset(w * 0.74, h * 0.54), 2.2, rubyPaint);
    canvas.drawCircle(Offset(w, h * 0.28), 2.8, jewelPaint);

    // Jewels on the base band
    canvas.drawCircle(Offset(w * 0.25, h * 0.90), 1.8, emeraldPaint);
    canvas.drawCircle(Offset(w * 0.50, h * 0.90), 2.2, rubyPaint);
    canvas.drawCircle(Offset(w * 0.75, h * 0.90), 1.8, emeraldPaint);
  }

  @override
  bool shouldRepaint(covariant _RoyalCrownPainter oldDelegate) => false;
}
