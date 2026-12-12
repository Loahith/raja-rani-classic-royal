import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/online_models.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';
import 'widgets/online_shared_widgets.dart';

/// Entry menu for Stage 6 Private Online Multiplayer.
class OnlineMenuScreen extends StatefulWidget {
  const OnlineMenuScreen({super.key});

  @override
  State<OnlineMenuScreen> createState() => _OnlineMenuScreenState();
}

class _OnlineMenuScreenState extends State<OnlineMenuScreen> {
  bool _isCreatingRoom = false;
  String? _errorMessage;

  Future<void> _createPrivateRoom() async {
    if (_isCreatingRoom) return;
    final online = OnlineScope.of(context);
    online.clearError();
    setState(() {
      _isCreatingRoom = true;
      _errorMessage = null;
    });

    GameScope.of(context).playUiClick();
    final res = await online.createRoom(const OnlineRoomSettings());

    if (!mounted) return;
    setState(() => _isCreatingRoom = false);

    if (res.ok) {
      Navigator.pushNamed(context, AppRoutes.onlineLobby);
    } else {
      setState(() {
        _errorMessage =
            res.error ?? online.lastError ?? 'Could not create private room.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    final online = OnlineScope.of(context);
    final game = GameScope.of(context);
    final profile = account.profile;
    final isAuthenticated = account.isAuthenticated && profile != null;
    final activeError = _errorMessage ?? online.lastError;

    return RoyalScaffold(
      title: 'Private Online Court',
      scene: PalaceScene.palaceCourtyard,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (isAuthenticated &&
                    (online.connectionStatus !=
                            OnlineConnectionStatus.disconnected ||
                        _isCreatingRoom)) ...[
                  Center(
                    child: OnlineConnectionPill(status: online.connectionStatus),
                  ),
                  const SizedBox(height: 10),
                ],
                if (_isCreatingRoom) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: RoyalTheme.brightGold,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              online.connectionStatus ==
                                      OnlineConnectionStatus.connected
                                  ? 'Creating your private royal room...'
                                  : 'Connecting to Royal Multiplayer Server...',
                              style: const TextStyle(
                                color: RoyalTheme.creamText,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (activeError != null && !_isCreatingRoom) ...[
                  Card(
                    color: const Color(0x55CF6679),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.wifi_off_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              activeError,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        if (isAuthenticated) ...[
                          RoyalCharacterPortrait(
                            avatarId: profile.avatarId,
                            size: 68,
                            isHighlighted: true,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            profile.displayName,
                            style: const TextStyle(
                              color: RoyalTheme.creamText,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '@${profile.username}',
                            style: const TextStyle(
                              color: RoyalTheme.brightGold,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ] else ...[
                          const Icon(
                            Icons.lock_person_rounded,
                            size: 54,
                            color: RoyalTheme.royalGold,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Google Account Required',
                            style: TextStyle(
                              color: RoyalTheme.creamText,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Private online rooms require a signed-in player account. Guest Mode stays available for offline Pass & Play.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: RoyalTheme.mutedLavender,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (isAuthenticated) ...[
                  RoyalPrimaryButton(
                    key: const ValueKey('online_create_room_nav'),
                    label: _isCreatingRoom
                        ? 'Creating Room...'
                        : 'Create Private Room',
                    icon: Icons.add_home_work_rounded,
                    onPressed: _isCreatingRoom ? null : _createPrivateRoom,
                  ),
                  const SizedBox(height: 12),
                  RoyalSecondaryButton(
                    key: const ValueKey('online_join_room_nav'),
                    label: 'Join Private Room',
                    icon: Icons.meeting_room_rounded,
                    onPressed: _isCreatingRoom
                        ? null
                        : () {
                            game.playUiClick();
                            Navigator.pushNamed(context, AppRoutes.onlineJoinRoom);
                          },
                  ),
                ] else ...[
                  RoyalPrimaryButton(
                    key: const ValueKey('online_require_login_button'),
                    label: 'Sign In to Play Online',
                    icon: Icons.login_rounded,
                    onPressed: () {
                      game.playUiClick();
                      Navigator.pushNamed(context, AppRoutes.login);
                    },
                  ),
                ],
                const SizedBox(height: 14),
                TextButton.icon(
                  key: const ValueKey('online_return_home_button'),
                  icon: const Icon(
                    Icons.home_rounded,
                    color: RoyalTheme.mutedLavender,
                  ),
                  label: const Text(
                    'Return to Home',
                    style: TextStyle(
                      color: RoyalTheme.mutedLavender,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: _isCreatingRoom
                      ? null
                      : () {
                          game.playUiClick();
                          Navigator.pop(context);
                        },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
