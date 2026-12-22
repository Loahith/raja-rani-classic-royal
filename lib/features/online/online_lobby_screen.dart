import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/game_constants.dart';
import '../../core/controllers/online_controller.dart';
import '../../core/models/custom_card_models.dart';
import '../../core/models/online_models.dart';
import '../../shared/widgets/bot_badge.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';
import 'widgets/online_shared_widgets.dart';

/// Real-time Private Online Room Lobby showing players, readiness, invite sharing,
/// live match configuration, and host Start Game controls.
class OnlineLobbyScreen extends StatefulWidget {
  const OnlineLobbyScreen({super.key});

  @override
  State<OnlineLobbyScreen> createState() => _OnlineLobbyScreenState();
}

class _OnlineLobbyScreenState extends State<OnlineLobbyScreen> {
  bool _navigatedToMatch = false;
  bool _isUpdating = false;

  void _checkPhaseNavigation(OnlinePublicState? state) {
    if (!mounted || state == null || _navigatedToMatch) return;
    if (state.phase != OnlineGamePhase.lobby) {
      _navigatedToMatch = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.pushReplacementNamed(context, AppRoutes.onlineGame);
        }
      });
    }
  }

  Future<void> _copyRoomCode(String code) async {
    GameScope.of(context).playUiClick();
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Room code "$code" copied to clipboard!'),
        backgroundColor: const Color(0xFF1B5E20),
      ),
    );
  }

  Future<void> _shareInvite(String code) async {
    GameScope.of(context).playUiClick();
    final message =
        'Join my Raja Rani Classic Royal game!\n\nRoom Code: $code\n\nOpen Raja Rani: Classic Royal and enter the code to join.';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: message,
          subject: 'Raja Rani Classic Royal Invite ($code)',
        ),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: message));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invite message copied to clipboard!'),
          ),
        );
      }
    }
  }

  Future<void> _confirmLeaveRoom() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF230C3E),
        title: const Text(
          'Leave Private Room?',
          style: TextStyle(color: RoyalTheme.brightGold),
        ),
        content: const Text(
          'Are you sure you want to leave this online lobby?',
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

    if (confirm == true && mounted) {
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

  @override
  Widget build(BuildContext context) {
    final online = OnlineScope.of(context);
    final account = AccountScope.of(context);
    final game = GameScope.of(context);
    final state = online.publicState;
    final myUserId = account.profile?.id ?? online.privateState?.playerId;

    _checkPhaseNavigation(state);

    if (state == null) {
      return RoyalScaffold(
        title: 'Online Lobby',
        scene: PalaceScene.palaceCourtyard,
        showBackButton: false,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Not currently connected to a room.',
                style: TextStyle(color: RoyalTheme.creamText),
              ),
              const SizedBox(height: 12),
              RoyalPrimaryButton(
                label: 'Back to Online Menu',
                icon: Icons.arrow_back_rounded,
                onPressed: () => Navigator.pushReplacementNamed(
                  context,
                  AppRoutes.onlineMenu,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final isHost = state.hostPlayerId == myUserId;
    final me = myUserId != null ? state.playerById(myUserId) : null;
    final canStart = isHost && state.canHostStart && !_isUpdating;

    return RoyalScaffold(
      title: 'Royal Room Lobby',
      scene: PalaceScene.palaceCourtyard,
      showBackButton: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Connection & Room Code Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  Row(
                    children: [
                      OnlineConnectionPill(status: online.connectionStatus),
                      const Spacer(),
                      Text(
                        '${state.players.length} / ${GameConstants.maxPlayers} Players',
                        key: const ValueKey('lobby_player_count'),
                        style: const TextStyle(
                          color: RoyalTheme.brightGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'PRIVATE ROOM CODE',
                    style: TextStyle(
                      color: RoyalTheme.mutedLavender,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    state.roomCode,
                    key: const ValueKey('lobby_room_code_text'),
                    style: const TextStyle(
                      color: RoyalTheme.brightGold,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('lobby_copy_code_button'),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy Code'),
                        onPressed: () => _copyRoomCode(state.roomCode),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        key: const ValueKey('lobby_share_invite_button'),
                        icon: const Icon(Icons.share_rounded, size: 16),
                        label: const Text('Share Invite'),
                        onPressed: () => _shareInvite(state.roomCode),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (online.lastError != null || online.lastNotice != null) ...[
            const SizedBox(height: 8),
            Card(
              color: online.lastError != null
                  ? const Color(0x55CF6679)
                  : const Color(0x552E7D32),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(
                  online.lastError ?? online.lastNotice!,
                  style: const TextStyle(
                    color: RoyalTheme.creamText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),

          // Scrollable Player List + Match Config
          Expanded(
            child: ListView(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Court Members (${state.players.length}/${GameConstants.minPlayers}+ needed)',
                          style: const TextStyle(
                            color: RoyalTheme.royalGold,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final player in state.players) ...[
                          Container(
                            key: ValueKey('lobby_player_${player.id}'),
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: player.isHost
                                    ? RoyalTheme.royalGold.withValues(alpha: 0.7)
                                    : Colors.white12,
                              ),
                            ),
                            child: Row(
                              children: [
                                RoyalCharacterPortrait(
                                  avatarId: player.avatarId,
                                  size: 42,
                                  isHighlighted: player.isReady,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              player.displayName,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: RoyalTheme.creamText,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                          if (player.isHost) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: RoyalTheme.royalGold,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Text(
                                                'HOST',
                                                style: TextStyle(
                                                  color: Color(0xFF1A082E),
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ],
                                          if (player.isBot) ...[
                                            const SizedBox(width: 6),
                                            const BotBadge(compact: true),
                                          ],
                                        ],
                                      ),
                                      Text(
                                        player.isBot
                                            ? 'AI Filler Bot'
                                            : '@${player.username} • ${player.isConnected ? 'Online' : 'Reconnecting...'}',
                                        style: TextStyle(
                                          color: player.isBot
                                              ? RoyalTheme.royalGold
                                              : player.isConnected
                                                  ? RoyalTheme.mutedLavender
                                                  : RoyalTheme.amberGold,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: player.isReady
                                        ? RoyalTheme.emeraldSuccess.withValues(alpha: 0.22)
                                        : Colors.white10,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: player.isReady
                                          ? RoyalTheme.emeraldSuccess
                                          : Colors.white24,
                                    ),
                                  ),
                                  child: Text(
                                    player.isReady ? 'READY' : 'WAITING',
                                    style: TextStyle(
                                      color: player.isReady
                                          ? RoyalTheme.emeraldSuccess
                                          : RoyalTheme.mutedLavender,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                if (isHost && player.isBot) ...[
                                  const SizedBox(width: 4),
                                  IconButton(
                                    key: ValueKey('lobby_remove_bot_${player.id}'),
                                    tooltip: 'Remove Bot',
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 28,
                                      minHeight: 28,
                                    ),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: RoyalTheme.mutedLavender,
                                    ),
                                    onPressed: () {
                                      game.playUiClick();
                                      online.removeFillerBot(botId: player.id);
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _OnlineFillerBotsCard(
                  state: state,
                  isHost: isHost,
                  onPlayClick: game.playUiClick,
                  onFillToMin: () {
                    online.fillWithBots(
                      targetCount: GameConstants.minPlayers,
                    );
                  },
                  onAddBot: () {
                    online.addFillerBot();
                  },
                  onRemoveBot: () {
                    online.removeFillerBot();
                  },
                ),
                const SizedBox(height: 8),
                _OnlineRoundsCard(
                  targetRounds: state.settings.targetRounds,
                  readOnly: !isHost,
                  onPlayClick: game.playUiClick,
                  onChanged: (rounds) {
                    if (!isHost) return;
                    online.updateSettings(
                      state.settings.copyWith(targetRounds: rounds),
                    );
                  },
                ),
                const SizedBox(height: 8),
                _OnlineCustomCardsCard(
                  online: online,
                  onPlayClick: game.playUiClick,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Bottom Action Bar: Ready Toggle / Start Match / Leave
          if (me != null && !isHost) ...[
            RoyalPrimaryButton(
              key: const ValueKey('lobby_ready_toggle_button'),
              label: me.isReady ? 'Cancel Ready' : 'Mark Ready',
              icon: me.isReady ? Icons.close_rounded : Icons.check_circle_rounded,
              onPressed: () async {
                game.playUiClick();
                await online.setReady(!me.isReady);
              },
            ),
            const SizedBox(height: 8),
          ],
          if (isHost) ...[
            RoyalPrimaryButton(
              key: const ValueKey('lobby_start_match_button'),
              label: state.players.length < GameConstants.minPlayers
                  ? 'Need ${GameConstants.minPlayers - state.players.length} More Player(s)'
                  : !state.canHostStart
                      ? 'Waiting for All Players Ready'
                      : 'Start Online Match',
              icon: Icons.play_arrow_rounded,
              onPressed: canStart
                  ? () async {
                      setState(() => _isUpdating = true);
                      game.playUiClick();
                      await online.startMatch();
                      if (mounted) {
                        setState(() => _isUpdating = false);
                      }
                    }
                  : null,
            ),
            const SizedBox(height: 8),
          ],
          TextButton.icon(
            key: const ValueKey('lobby_leave_room_button'),
            icon: const Icon(Icons.exit_to_app_rounded, color: RoyalTheme.crimsonAlert),
            label: const Text(
              'Leave Room',
              style: TextStyle(
                color: RoyalTheme.crimsonAlert,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: _confirmLeaveRoom,
          ),
        ],
      ),
    );
  }
}

class _OnlineFillerBotsCard extends StatelessWidget {
  const _OnlineFillerBotsCard({
    required this.state,
    required this.isHost,
    required this.onPlayClick,
    required this.onFillToMin,
    required this.onAddBot,
    required this.onRemoveBot,
  });

  final OnlinePublicState state;
  final bool isHost;
  final VoidCallback onPlayClick;
  final VoidCallback onFillToMin;
  final VoidCallback onAddBot;
  final VoidCallback onRemoveBot;

  @override
  Widget build(BuildContext context) {
    final botCount = state.botCount;
    final canAddMore = state.players.length < GameConstants.maxPlayers;
    final needsMinFill = state.players.length < GameConstants.minPlayers;

    return Card(
      key: const ValueKey('lobby_filler_bots_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.smart_toy_rounded,
                  color: RoyalTheme.royalGold,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Text(
                  'AI Filler Bots',
                  style: TextStyle(
                    color: RoyalTheme.royalGold,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '$botCount Bot${botCount == 1 ? '' : 's'} • ${state.players.length}/${GameConstants.maxPlayers} Seats',
                  style: const TextStyle(
                    color: RoyalTheme.mutedLavender,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (isHost) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (needsMinFill)
                    OutlinedButton.icon(
                      key: const ValueKey('lobby_fill_to_min_bots_button'),
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                      label: const Text('Fill to 4 Seats'),
                      onPressed: () {
                        onPlayClick();
                        onFillToMin();
                      },
                    ),
                  OutlinedButton.icon(
                    key: const ValueKey('lobby_add_bot_button'),
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                    label: const Text('Add Bot'),
                    onPressed: canAddMore
                        ? () {
                            onPlayClick();
                            onAddBot();
                          }
                        : null,
                  ),
                  OutlinedButton.icon(
                    key: const ValueKey('lobby_remove_bot_button'),
                    icon: const Icon(Icons.person_remove_rounded, size: 16),
                    label: const Text('Remove Bot'),
                    onPressed: botCount > 0
                        ? () {
                            onPlayClick();
                            onRemoveBot();
                          }
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Bots fill empty seats automatically and step aside if friends join.',
                style: TextStyle(
                  color: RoyalTheme.mutedLavender,
                  fontSize: 11,
                ),
              ),
            ] else
              Text(
                botCount == 0
                    ? 'No AI filler bots in this room.'
                    : '$botCount AI Filler Bot(s) active',
                style: const TextStyle(
                  color: RoyalTheme.mutedLavender,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OnlineRoundsCard extends StatefulWidget {
  const _OnlineRoundsCard({
    required this.targetRounds,
    required this.readOnly,
    required this.onPlayClick,
    required this.onChanged,
  });

  final int targetRounds;
  final bool readOnly;
  final VoidCallback onPlayClick;
  final ValueChanged<int> onChanged;

  @override
  State<_OnlineRoundsCard> createState() => _OnlineRoundsCardState();
}

class _OnlineRoundsCardState extends State<_OnlineRoundsCard> {
  late final TextEditingController _customRoundController;
  bool _useCustomRounds = false;

  @override
  void initState() {
    super.initState();
    _useCustomRounds =
        !GameConstants.presetRoundCounts.contains(widget.targetRounds);
    _customRoundController = TextEditingController(
      text: widget.targetRounds.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant _OnlineRoundsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetRounds != widget.targetRounds &&
        !GameConstants.presetRoundCounts.contains(widget.targetRounds)) {
      _useCustomRounds = true;
      _customRoundController.text = widget.targetRounds.toString();
    }
  }

  @override
  void dispose() {
    _customRoundController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rounds = widget.targetRounds;
    return Card(
      key: const ValueKey('lobby_rounds_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.repeat_rounded,
                  color: RoyalTheme.royalGold,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Text(
                  'Number of Rounds',
                  style: TextStyle(
                    color: RoyalTheme.royalGold,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  '$rounds ${rounds == 1 ? 'Round' : 'Rounds'}',
                  style: const TextStyle(
                    color: RoyalTheme.brightGold,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in GameConstants.presetRoundCounts)
                  ChoiceChip(
                    key: ValueKey('online_round_chip_$r'),
                    label: Text(r == 1 ? '1 Round' : '$r Rounds'),
                    selected: !_useCustomRounds && rounds == r,
                    onSelected: widget.readOnly
                        ? null
                        : (_) {
                            widget.onPlayClick();
                            setState(() => _useCustomRounds = false);
                            widget.onChanged(r);
                          },
                  ),
                ChoiceChip(
                  key: const ValueKey('online_round_chip_custom'),
                  label: const Text('Custom'),
                  selected: _useCustomRounds,
                  onSelected: widget.readOnly
                      ? null
                      : (_) {
                          widget.onPlayClick();
                          setState(() => _useCustomRounds = true);
                        },
                ),
              ],
            ),
            if (_useCustomRounds) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: 170,
                child: TextField(
                  key: const ValueKey('online_custom_rounds_input'),
                  controller: _customRoundController,
                  enabled: !widget.readOnly,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: RoyalTheme.creamText),
                  decoration: const InputDecoration(
                    labelText: 'Rounds (1–10)',
                    isDense: true,
                  ),
                  onChanged: (raw) {
                    final parsed = int.tryParse(raw.trim());
                    if (parsed != null &&
                        parsed >= GameConstants.minRounds &&
                        parsed <= GameConstants.maxRounds) {
                      widget.onChanged(parsed);
                    }
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OnlineCustomCardsCard extends StatelessWidget {
  const _OnlineCustomCardsCard({
    required this.online,
    required this.onPlayClick,
  });

  final OnlineController online;
  final VoidCallback onPlayClick;

  Future<void> _handleShareToggle(BuildContext context, bool nextValue) async {
    onPlayClick();
    final customCards = CustomCardScope.of(context);
    if (!nextValue) {
      await online.setCustomCardSharing(consent: false);
      return;
    }

    final payload = await customCards.exportValidatedSharePayload();
    if (!context.mounted) return;
    if (payload.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Customize at least one role card first before sharing in a room.',
          ),
        ),
      );
      return;
    }

    final consent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF230C3E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: RoyalTheme.royalGold, width: 1.4),
        ),
        title: const Text(
          'Share Custom Card Portraits?',
          style: TextStyle(
            color: RoyalTheme.brightGold,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Text(
          'Sharing will make your ${payload.length} active custom role portrait(s) visible to players currently in this room during the match.\n\n• Photos stay private to you unless you share.\n• Secret game roles remain hidden.\n• Shared images are removed when the room closes.',
          style: const TextStyle(color: RoyalTheme.creamText, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Keep Private',
              style: TextStyle(color: RoyalTheme.mutedLavender),
            ),
          ),
          ElevatedButton(
            key: const ValueKey('online_confirm_share_cards_button'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Share with Room'),
          ),
        ],
      ),
    );

    if (consent == true && context.mounted) {
      final res =
          await online.setCustomCardSharing(consent: true, cards: payload);
      if (!context.mounted) return;
      if (res.ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Shared ${payload.length} custom card portrait(s) with the room!',
            ),
            backgroundColor: const Color(0xFF1B5E20),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res.error ??
                  'Could not share custom cards. Please check your connection and try again.',
            ),
            backgroundColor: RoyalTheme.crimsonAlert,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final customCards = CustomCardScope.of(context);
    return Card(
      key: const ValueKey('lobby_custom_cards_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.style_rounded,
                  color: RoyalTheme.royalGold,
                  size: 18,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Custom Photo Cards',
                    style: TextStyle(
                      color: RoyalTheme.royalGold,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  key: const ValueKey('lobby_customize_cards_button'),
                  onPressed: () {
                    onPlayClick();
                    Navigator.pushNamed(context, AppRoutes.customCards);
                  },
                  child: Text(
                    '${customCards.mode.displayName} (${customCards.state.activeCount})',
                    style: const TextStyle(
                      color: RoyalTheme.brightGold,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              key: const ValueKey('online_share_custom_cards_switch'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                'Share My Custom Cards in Room',
                style: TextStyle(
                  color: RoyalTheme.creamText,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                online.shareMyCustomCards
                    ? 'Shared with room players (${online.roomSharedCustomCardCount} room cards active).'
                    : 'Private on your device only unless enabled.',
                style: const TextStyle(
                  color: RoyalTheme.mutedLavender,
                  fontSize: 11.5,
                ),
              ),
              value: online.shareMyCustomCards,
              onChanged: (v) => _handleShareToggle(context, v),
            ),
            if (online.roomSharedCustomCardCount > 0 &&
                !online.shareMyCustomCards)
              SwitchListTile(
                key: const ValueKey('online_view_shared_cards_switch'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Show Room Shared Custom Cards',
                  style: TextStyle(
                    color: RoyalTheme.creamText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${online.roomSharedCustomCardCount} card(s) shared by ${online.sharedContributors.join(', ')}',
                  style: const TextStyle(
                    color: RoyalTheme.mutedLavender,
                    fontSize: 11.5,
                  ),
                ),
                value: online.showRoomSharedCustomCards,
                onChanged: (v) {
                  onPlayClick();
                  online.setShowRoomSharedCustomCards(v);
                },
              ),
          ],
        ),
      ),
    );
  }
}
