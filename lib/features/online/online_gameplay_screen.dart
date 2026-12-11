import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/controllers/online_controller.dart';
import '../../core/models/online_models.dart';
import '../../core/models/role.dart';
import '../../shared/widgets/role_badge.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_celebration_overlay.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_chit_card.dart';
import '../../shared/widgets/royal_scaffold.dart';
import '../../shared/widgets/royal_table_arena.dart';
import 'widgets/online_shared_widgets.dart';

/// Real-time synchronized Online Gameplay coordinator screen rendering:
/// - Role Reveal (strictly private card for local device + public Raja)
/// - Rank Hunt (authorized guess controls + synchronized timer + connection pill)
/// - Guess Feedback (verdict / card swap animation without leaking secrets)
/// - Round Result (public round reveal & cumulative scores)
/// - Match Result (final podium, ties, Return to Lobby / Exit)
class OnlineGameplayScreen extends StatefulWidget {
  const OnlineGameplayScreen({super.key});

  @override
  State<OnlineGameplayScreen> createState() => _OnlineGameplayScreenState();
}

class _OnlineGameplayScreenState extends State<OnlineGameplayScreen> {
  String? _selectedSuspectId;
  bool _isRoleCardRevealed = false;
  int? _lastRoleRevealRound;
  bool _hideSecretCard = false;
  bool _submitting = false;
  bool _navigatedBackToLobby = false;
  int? _activeSwapVerdictVersion;
  bool _swapReadyToReveal = false;
  bool _swapRevealRequested = false;
  bool _swapCardRevealed = false;

  Future<void> _confirmExitMatch() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF230C3E),
        title: const Text(
          'Leave Online Match?',
          style: TextStyle(color: RoyalTheme.brightGold),
        ),
        content: const Text(
          'Leaving now removes you from this private room.',
          style: TextStyle(color: RoyalTheme.creamText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RoyalTheme.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );

    if (leave == true && mounted) {
      await OnlineScope.of(context).leaveRoom();
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.home,
          (r) => false,
        );
      }
    }
  }

  String _formatSeconds(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final online = OnlineScope.of(context);
    final account = AccountScope.of(context);
    final game = GameScope.of(context);
    final state = online.publicState;
    final priv = online.privateState;
    final myUserId = account.profile?.id ?? priv?.playerId;

    if (state == null) {
      return RoyalScaffold(
        title: 'Online Match',
        showBackButton: false,
        scene: PalaceScene.nightPalace,
        body: Center(
          child: RoyalPrimaryButton(
            label: 'Return Home',
            icon: Icons.home_rounded,
            onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context,
              AppRoutes.home,
              (r) => false,
            ),
          ),
        ),
      );
    }

    if (state.phase == OnlineGamePhase.lobby && !_navigatedBackToLobby) {
      _navigatedBackToLobby = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.pushReplacementNamed(context, AppRoutes.onlineLobby);
        }
      });
    }

    if (state.phase == OnlineGamePhase.roleReveal &&
        _lastRoleRevealRound != state.roundNumber) {
      _lastRoleRevealRound = state.roundNumber;
      _isRoleCardRevealed = false;
    }

    final isHost = state.hostPlayerId == myUserId;
    final myPlayerName = (myUserId != null
            ? state.playerById(myUserId)?.displayName
            : null) ??
        account.profile?.displayName ??
        'You';
    final remaining = online.remainingTimerSeconds;

    final PalaceScene scene;
    final String title;
    switch (state.phase) {
      case OnlineGamePhase.roleReveal:
        scene = PalaceScene.chitSelectionRoom;
        title = 'Round ${state.roundNumber} of ${state.targetRounds} • Your Chit';
      case OnlineGamePhase.rankHunt:
        scene = PalaceScene.interrogationHall;
        title = 'Round ${state.roundNumber} of ${state.targetRounds} • Royal Hunt';
      case OnlineGamePhase.guessFeedback:
        scene = PalaceScene.royalCourtReveal;
        title = 'Round ${state.roundNumber} • Verdict';
      case OnlineGamePhase.roundResult:
        scene = (state.latestRoundSummary?.thiefCaught ?? false)
            ? PalaceScene.royalCourtReveal
            : PalaceScene.defeatScene;
        title = 'Round ${state.roundNumber} Results';
      case OnlineGamePhase.matchResult:
        scene = PalaceScene.victoryStage;
        title = 'Final Royal Standings';
      case OnlineGamePhase.lobby:
        scene = PalaceScene.palaceCourtyard;
        title = 'Royal Room Lobby';
    }

    return RoyalScaffold(
      title: title,
      scene: scene,
      showBackButton: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Synchronized Status Strip (Connection + Dealer + Timer + Leave)
          Row(
            children: [
              OnlineConnectionPill(status: online.connectionStatus),
              const SizedBox(width: 8),
              if (state.players.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: RoyalTheme.royalGold.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    'Dealer: ${state.players[state.dealerIndex % state.players.length].displayName}',
                    style: const TextStyle(
                      color: RoyalTheme.creamText,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const Spacer(),
              if (remaining != null) ...[
                Container(
                  key: const ValueKey('online_timer_badge'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: remaining <= 15
                        ? RoyalTheme.crimsonAlert.withValues(alpha: 0.25)
                        : Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: remaining <= 15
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
                        color: remaining <= 15
                            ? RoyalTheme.crimsonAlert
                            : RoyalTheme.brightGold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _formatSeconds(remaining),
                        style: TextStyle(
                          color: remaining <= 15
                              ? RoyalTheme.crimsonAlert
                              : RoyalTheme.brightGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
              ],
              IconButton(
                key: const ValueKey('online_leave_match_icon'),
                tooltip: 'Leave Match',
                icon: const Icon(
                  Icons.exit_to_app_rounded,
                  color: RoyalTheme.crimsonAlert,
                  size: 22,
                ),
                onPressed: _confirmExitMatch,
              ),
            ],
          ),
          if (online.lastError != null) ...[
            const SizedBox(height: 6),
            Card(
              color: const Color(0x55CF6679),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  online.lastError!,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),

          // Active Synchronized Phase View
          Expanded(
            child: _buildPhaseBody(
              context: context,
              online: online,
              state: state,
              priv: priv,
              myUserId: myUserId,
              myPlayerName: myPlayerName,
              isHost: isHost,
              onPlayClick: game.playUiClick,
              onPlayFlip: game.playCardFlipSfx,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhaseBody({
    required BuildContext context,
    required OnlineController online,
    required OnlinePublicState state,
    required OnlinePrivateState? priv,
    required String? myUserId,
    required String myPlayerName,
    required bool isHost,
    required VoidCallback onPlayClick,
    required VoidCallback onPlayFlip,
  }) {
    switch (state.phase) {
      case OnlineGamePhase.roleReveal:
        return _buildRoleRevealView(
          online: online,
          state: state,
          priv: priv,
          myPlayerName: myPlayerName,
          isHost: isHost,
          onPlayClick: onPlayClick,
          onPlayFlip: onPlayFlip,
        );
      case OnlineGamePhase.rankHunt:
        return _buildRankHuntView(
          online: online,
          state: state,
          priv: priv,
          myUserId: myUserId,
          onPlayClick: onPlayClick,
        );
      case OnlineGamePhase.guessFeedback:
        return _buildGuessFeedbackView(
          online: online,
          state: state,
          priv: priv,
          myUserId: myUserId,
          isHost: isHost,
          onPlayClick: onPlayClick,
        );
      case OnlineGamePhase.roundResult:
        return _buildRoundResultView(
          online: online,
          state: state,
          isHost: isHost,
          onPlayClick: onPlayClick,
        );
      case OnlineGamePhase.matchResult:
        return _buildMatchResultView(
          context: context,
          online: online,
          state: state,
          isHost: isHost,
          onPlayClick: onPlayClick,
        );
      case OnlineGamePhase.lobby:
        return const Center(child: CircularProgressIndicator());
    }
  }

  Widget _buildRoleRevealView({
    required OnlineController online,
    required OnlinePublicState state,
    required OnlinePrivateState? priv,
    required String myPlayerName,
    required bool isHost,
    required VoidCallback onPlayClick,
    required VoidCallback onPlayFlip,
  }) {
    final myRole = priv?.myRole;
    final king = state.kingPlayerId != null
        ? state.playerById(state.kingPlayerId!)
        : null;
    final isRevealed = myRole != null && _isRoleCardRevealed;

    void toggleRoleCardReveal() {
      if (myRole == null) return;
      onPlayFlip();
      setState(() => _isRoleCardRevealed = !_isRoleCardRevealed);
    }

    final faceDownCard = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          decoration: ShapeDecoration(
            shape: const StadiumBorder(
              side: BorderSide(
                color: Color(0xFFFFF0A8),
                width: 1.2,
              ),
            ),
            gradient: const LinearGradient(
              colors: [Color(0xFF260838), Color(0xFF140220)],
            ),
            shadows: const [
              BoxShadow(
                color: Color(0x55E5B540),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_rounded,
                size: 13,
                color: Color(0xFFFFDF72),
              ),
              const SizedBox(width: 6),
              Text(
                myPlayerName.toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFFFFF0A8),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'Georgia',
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: 196,
          height: 351,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: RoyalTheme.brightGold, width: 2.4),
            boxShadow: [
              BoxShadow(
                color: RoyalTheme.brightGold.withValues(alpha: 0.38),
                blurRadius: 22,
              ),
              const BoxShadow(
                color: Colors.black54,
                blurRadius: 16,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  AppAssets.cardBackArtwork,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    decoration: const BoxDecoration(
                      gradient: RoyalTheme.royalCardGradient,
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.verified_user_rounded,
                        color: RoyalTheme.royalGold,
                        size: 52,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 14,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: RoyalTheme.brightGold.withValues(alpha: 0.85),
                        ),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.touch_app_rounded,
                              size: 15,
                              color: RoyalTheme.brightGold,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'TAP TO REVEAL',
                              style: TextStyle(
                                color: RoyalTheme.brightGold,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Card(
                key: const ValueKey('online_private_role_card'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'YOUR SECRET ROYAL ROLE',
                        style: TextStyle(
                          color: RoyalTheme.royalGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (myRole != null)
                        MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            key: const ValueKey('online_role_flip_card'),
                            onTap: toggleRoleCardReveal,
                            child: FlipRevealChitCard(
                              isRevealed: isRevealed,
                              front: faceDownCard,
                              back: RoyalRoleCard(
                                role: myRole,
                                playerName: myPlayerName,
                                customPortrait: online.effectivePortraitForRole(
                                  myRole,
                                  CustomCardScope.maybeOf(context),
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        faceDownCard,
                      const SizedBox(height: 12),
                      if (myRole == null)
                        const Text(
                          'Dealing your secret royal card...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: RoyalTheme.mutedLavender,
                            fontSize: 13,
                          ),
                        )
                      else if (isRevealed) ...[
                        RoleBadge(role: myRole),
                        const SizedBox(height: 8),
                        Text(
                          RoleCatalog.of(myRole).description,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RoyalTheme.mutedLavender,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tap the card again to hide your role',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: RoyalTheme.royalGold,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ] else
                        const Text(
                          'Tap the royal card above to reveal your secret role.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: RoyalTheme.creamText,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (king != null) ...[
                        const Divider(height: 22, color: Colors.white24),
                        Text(
                          'Public Announcement: ${king.displayName} holds the Raja!',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RoyalTheme.brightGold,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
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
        const SizedBox(height: 10),
        if (isHost)
          RoyalPrimaryButton(
            key: const ValueKey('online_begin_hunt_button'),
            label: 'Begin Royal Hunt',
            icon: Icons.gavel_rounded,
            onPressed: _submitting
                ? null
                : () async {
                    setState(() => _submitting = true);
                    onPlayClick();
                    await online.beginHunt();
                    if (mounted) setState(() => _submitting = false);
                  },
          )
        else
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Waiting for the host to begin the Royal Hunt...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: RoyalTheme.mutedLavender,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRankHuntView({
    required OnlineController online,
    required OnlinePublicState state,
    required OnlinePrivateState? priv,
    required String? myUserId,
    required VoidCallback onPlayClick,
  }) {
    final searcherId = state.currentSearcherPlayerId;
    final searcher = searcherId != null ? state.playerById(searcherId) : null;
    final searcherRole = state.currentSearcherRole;
    final targetRole = state.targetRole;

    if (searcher == null || searcherRole == null || targetRole == null) {
      return const Center(child: Text('Synchronizing active turn...'));
    }

    final isMyTurn = myUserId != null && myUserId == searcher.id;
    final myRole = priv?.myRole;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Private quick peek pill
        if (myRole != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: RoyalTheme.royalGold.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.shield_rounded,
                  color: RoyalTheme.brightGold,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  _hideSecretCard
                      ? 'Your Secret Role: Hidden'
                      : 'Your Secret Role: ${RoleCatalog.of(myRole).displayName}',
                  key: const ValueKey('online_my_secret_role_banner'),
                  style: const TextStyle(
                    color: RoyalTheme.creamText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () =>
                      setState(() => _hideSecretCard = !_hideSecretCard),
                  child: Icon(
                    _hideSecretCard
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                    color: RoyalTheme.royalGold,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),

        // Center Royal Table with Players Seated Around Perimeter
        Expanded(
          child: RoyalTableArena(
            targetRole: targetRole,
            roundNumber: state.roundNumber,
            selectedSeatId: isMyTurn ? _selectedSuspectId : null,
            canSelect: isMyTurn && !_submitting,
            hideLocalSecretRole: _hideSecretCard,
            seatKeyBuilder: (seat) => ValueKey('online_suspect_${seat.id}'),
            onSelectSeat: (seat) {
              onPlayClick();
              setState(() => _selectedSuspectId = seat.id);
            },
            seats: state.players
                .map(
                  (p) => RoyalTableSeat(
                    id: p.id,
                    displayName: p.displayName,
                    seatIndex: p.seatIndex,
                    avatarId: p.avatarId,
                    score: p.totalScore,
                    isBot: p.isBot,
                    isConnected: p.isConnected,
                    isCurrentSearcher: p.id == searcher.id,
                    isLocalPlayer: p.id == myUserId,
                    isEligibleTarget: p.id != searcher.id &&
                        !state.confirmedPlayerIds.contains(p.id),
                    confirmedRole: state.confirmedRoles[p.id],
                    localSecretRole: p.id == myUserId ? myRole : null,
                  ),
                )
                .toList(growable: false),
          ),
        ),
        const SizedBox(height: 8),
        if (isMyTurn)
          RoyalPrimaryButton(
            key: const ValueKey('online_submit_guess_button'),
            label: _selectedSuspectId == null
                ? 'Tap a Suspect First'
                : 'Accuse ${state.playerById(_selectedSuspectId!)?.displayName ?? 'Player'}',
            icon: Icons.gavel_rounded,
            onPressed: (_selectedSuspectId == null || _submitting)
                ? null
                : () async {
                    final targetId = _selectedSuspectId!;
                    setState(() {
                      _submitting = true;
                      _selectedSuspectId = null;
                    });
                    onPlayClick();
                    await online.submitGuess(targetId);
                    if (mounted) setState(() => _submitting = false);
                  },
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (searcher.isBot) ...[
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: RoyalTheme.royalGold,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Flexible(
                    child: Text(
                      searcher.isBot
                          ? '${searcher.displayName} (AI Bot) is analyzing the court and deciding...'
                          : 'Waiting for ${searcher.displayName} to make their accusation...',
                      key: const ValueKey('online_waiting_turn_banner'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: RoyalTheme.mutedLavender,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildGuessFeedbackView({
    required OnlineController online,
    required OnlinePublicState state,
    required OnlinePrivateState? priv,
    required String? myUserId,
    required bool isHost,
    required VoidCallback onPlayClick,
  }) {
    final guess = state.latestGuess;
    if (guess == null) {
      return const Center(child: Text('Waiting for guess verdict...'));
    }

    final searcher = state.playerById(guess.searcherPlayerId);
    final guessed = state.playerById(guess.guessedPlayerId);
    final targetDef = RoleCatalog.of(guess.targetRole);
    final amISwappedParticipant = myUserId != null &&
        (myUserId == guess.searcherPlayerId ||
            myUserId == guess.guessedPlayerId);
    final requiresMyReveal =
        guess.cardsSwapped && amISwappedParticipant && priv?.myRole != null;
    if (_activeSwapVerdictVersion != state.stateVersion) {
      _activeSwapVerdictVersion = state.stateVersion;
      _swapReadyToReveal = false;
      _swapRevealRequested = false;
      _swapCardRevealed = false;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!guess.cardsSwapped)
          Expanded(
            child: ListView(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        RoyalCharacterPortrait(
                          avatarId: guessed?.avatarId,
                          role: guess.targetRole,
                          size: 92,
                          isHighlighted: true,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          guess.nextTargetRole == null
                              ? 'THIEF CAUGHT!'
                              : '${targetDef.displayName.toUpperCase()} FOUND!',
                          style: const TextStyle(
                            color: RoyalTheme.emeraldSuccess,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${guessed?.displayName ?? 'Player'} is indeed the ${targetDef.displayName}!',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RoyalTheme.creamText,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        RoleBadge(role: guess.targetRole),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          )
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                children: [
                  const Text(
                    'WRONG GUESS — CARDS SWAPPED!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: RoyalTheme.crimsonAlert,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${searcher?.displayName ?? 'Searcher'} and ${guessed?.displayName ?? 'Target'} swapped chits! ${guessed?.displayName ?? 'Target'} now searches for ${targetDef.displayName}.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: RoyalTheme.creamText,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: RoyalTableArena(
              targetRole: guess.nextTargetRole ?? guess.targetRole,
              roundNumber: state.roundNumber,
              canSelect: false,
              hideLocalSecretRole: _hideSecretCard,
              seats: state.players
                  .map(
                    (p) => RoyalTableSeat(
                      id: p.id,
                      displayName: p.displayName,
                      seatIndex: p.seatIndex,
                      avatarId: p.avatarId,
                      score: p.totalScore,
                      isBot: p.isBot,
                      isConnected: p.isConnected,
                      isCurrentSearcher: p.id == guess.searcherPlayerId,
                      isLocalPlayer: p.id == myUserId,
                      confirmedRole: state.confirmedRoles[p.id],
                      localSecretRole: p.id == myUserId ? priv?.myRole : null,
                    ),
                  )
                  .toList(growable: false),
              swapSpec: RoyalTableSwapSpec(
                overlayKey: ValueKey(
                  '${amISwappedParticipant ? 'swap_part' : 'swap_spec'}_${state.stateVersion}_${guess.searcherPlayerId}_${guess.guessedPlayerId}',
                ),
                searcherPlayerId: guess.searcherPlayerId,
                guessedPlayerId: guess.guessedPlayerId,
                viewerPlayerId: amISwappedParticipant ? myUserId : null,
                revealedNewRole:
                    (amISwappedParticipant && priv?.myRole != null)
                        ? priv!.myRole
                        : null,
                allowFlipReveal:
                    amISwappedParticipant && priv?.myRole != null,
                revealRequested: _swapRevealRequested,
                onReadyToReveal: () {
                  if (mounted && !_swapReadyToReveal) {
                    setState(() => _swapReadyToReveal = true);
                  }
                },
                onCardRevealed: () {
                  if (mounted && !_swapCardRevealed) {
                    setState(() => _swapCardRevealed = true);
                  }
                },
                onSwapSound: onPlayClick,
                onFlipSound: onPlayClick,
                cardPortraitResolver: (role) => online.effectivePortraitForRole(
                  role,
                  CustomCardScope.maybeOf(context),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (requiresMyReveal && !_swapCardRevealed)
          RoyalPrimaryButton(
            key: const ValueKey('online_reveal_swapped_card_button'),
            label: _swapReadyToReveal
                ? 'Reveal My New Card'
                : 'Swapping Chits...',
            icon: Icons.visibility_rounded,
            onPressed: _swapReadyToReveal
                ? () {
                    onPlayClick();
                    setState(() => _swapRevealRequested = true);
                  }
                : null,
          )
        else
          Card(
            key: const ValueKey('online_auto_continue_status'),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                guess.nextTargetRole == null
                    ? 'Opening Round Results...'
                    : 'Continuing to next turn...',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: RoyalTheme.brightGold,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRoundResultView({
    required OnlineController online,
    required OnlinePublicState state,
    required bool isHost,
    required VoidCallback onPlayClick,
  }) {
    final summary = state.latestRoundSummary;
    if (summary == null) {
      return const Center(child: Text('Loading round results...'));
    }

    final isMatchComplete = state.roundNumber >= state.targetRounds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  summary.thiefCaught
                      ? Icons.verified_rounded
                      : Icons.running_with_errors_rounded,
                  color: summary.thiefCaught
                      ? RoyalTheme.emeraldSuccess
                      : RoyalTheme.crimsonAlert,
                  size: 30,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    summary.timedOut
                        ? 'Time Expired — Thief Escaped!'
                        : summary.thiefCaught
                            ? 'Royal Chain Complete — Thief Caught!'
                            : 'Round Complete — Thief Escaped!',
                    style: TextStyle(
                      color: summary.thiefCaught
                          ? RoyalTheme.emeraldSuccess
                          : RoyalTheme.crimsonAlert,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.separated(
            itemCount: summary.playerScores.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final entry = summary.playerScores[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      RoyalCharacterPortrait(
                        avatarId: entry.avatarId,
                        role: entry.role,
                        size: 48,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.playerName,
                              style: const TextStyle(
                                color: RoyalTheme.creamText,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                RoyalRoleCardThumbnail(
                                  role: entry.role,
                                  customPortrait: online.effectivePortraitForRole(
                                    entry.role,
                                    CustomCardScope.maybeOf(context),
                                  ),
                                  width: 24,
                                  height: 42,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: RoleBadge(
                                    role: entry.role,
                                    compact: true,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '+${entry.pointsEarned} pts',
                            style: const TextStyle(
                              color: RoyalTheme.royalGold,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Total: ${entry.cumulativeScore}',
                            style: const TextStyle(
                              color: RoyalTheme.mutedLavender,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        if (isHost)
          RoyalPrimaryButton(
            key: const ValueKey('online_round_next_button'),
            label: isMatchComplete
                ? 'View Final Match Results'
                : 'Start Next Round',
            icon: isMatchComplete
                ? Icons.emoji_events_rounded
                : Icons.arrow_forward_rounded,
            onPressed: _submitting
                ? null
                : () async {
                    setState(() => _submitting = true);
                    onPlayClick();
                    if (isMatchComplete) {
                      await online.finishMatch();
                    } else {
                      await online.startNextRound();
                    }
                    if (mounted) setState(() => _submitting = false);
                  },
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                isMatchComplete
                    ? 'Waiting for host to reveal Final Results...'
                    : 'Waiting for host to start the next round...',
                textAlign: TextAlign.center,
                style: const TextStyle(color: RoyalTheme.mutedLavender),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMatchResultView({
    required BuildContext context,
    required OnlineController online,
    required OnlinePublicState state,
    required bool isHost,
    required VoidCallback onPlayClick,
  }) {
    final result = state.matchResult;
    if (result == null || result.rankings.isEmpty) {
      return const Center(child: Text('Finalizing royal standings...'));
    }

    final winners = result.rankings.where((r) => r.isWinner).toList();
    final winnerNames = winners.map((w) => w.displayName).join(' & ');
    final top = winners.first;

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: RoyalTheme.royalCardGradient,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: RoyalTheme.royalGold, width: 2),
              ),
              child: Column(
                children: [
                  RoyalWinnerPortraits(
                    singleSize: 74,
                    sharedSize: 64,
                    winners: winners
                        .map(
                          (w) => RoyalWinnerAvatarSpec(
                            avatarId: w.avatarId,
                            role: w.lastRoundRole,
                          ),
                        )
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    result.hasSharedWinners ? 'SHARED WINNERS' : 'ROYAL WINNER',
                    style: const TextStyle(
                      color: RoyalTheme.royalGold,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    winnerNames,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: RoyalTheme.creamText,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${top.totalScore} pts • ${result.roundsPlayed} ${result.roundsPlayed == 1 ? 'Round' : 'Rounds'}',
                    style: const TextStyle(
                      color: RoyalTheme.brightGold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemCount: result.rankings.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final entry = result.rankings[index];
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: entry.isWinner
                                ? RoyalTheme.royalGold
                                : RoyalTheme.deepPurple,
                            child: Text(
                              '#${entry.rank}',
                              style: TextStyle(
                                color: entry.isWinner
                                    ? RoyalTheme.deepPurple
                                    : RoyalTheme.creamText,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          RoyalCharacterPortrait(
                            avatarId: entry.avatarId,
                            role: entry.lastRoundRole,
                            size: 42,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              entry.displayName,
                              style: const TextStyle(
                                color: RoyalTheme.creamText,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.totalScore} pts',
                            style: const TextStyle(
                              color: RoyalTheme.brightGold,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            if (isHost) ...[
              RoyalPrimaryButton(
                key: const ValueKey('online_return_lobby_button'),
                label: 'Return to Lobby',
                icon: Icons.replay_rounded,
                onPressed: () async {
                  onPlayClick();
                  await online.returnToLobby();
                },
              ),
              const SizedBox(height: 8),
            ],
            RoyalSecondaryButton(
              key: const ValueKey('online_exit_match_button'),
              label: 'Exit Room',
              icon: Icons.home_rounded,
              onPressed: () async {
                onPlayClick();
                await online.leaveRoom();
                if (context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    AppRoutes.home,
                    (r) => false,
                  );
                }
              },
            ),
          ],
        ),
        const Positioned.fill(
          child: IgnorePointer(child: RoyalConfettiBurst()),
        ),
      ],
    );
  }
}
