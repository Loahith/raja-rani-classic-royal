import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/online_models.dart' show OnlineConnectionStatus;
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_scaffold.dart';
import 'widgets/online_shared_widgets.dart';

/// Allows entering a 6-character private room code to join friends in real time.
class JoinRoomScreen extends StatefulWidget {
  const JoinRoomScreen({super.key});

  @override
  State<JoinRoomScreen> createState() => _JoinRoomScreenState();
}

class _JoinRoomScreenState extends State<JoinRoomScreen> {
  final _codeController = TextEditingController();
  bool _isJoining = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _joinRoom() async {
    final code = _codeController.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      setState(() {
        _errorMessage = 'Enter a valid 6-character room code (e.g., RR7K2P).';
      });
      return;
    }

    final online = OnlineScope.of(context);
    online.clearError();
    setState(() {
      _isJoining = true;
      _errorMessage = null;
    });

    GameScope.of(context).playUiClick();
    final res = await online.joinRoom(code);

    if (!mounted) return;
    setState(() => _isJoining = false);

    if (res.ok) {
      Navigator.pushReplacementNamed(context, AppRoutes.onlineLobby);
    } else {
      setState(() {
        _errorMessage = res.error ?? online.lastError ?? 'Failed to join room.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = OnlineScope.of(context);
    return RoyalScaffold(
      title: 'Join Private Room',
      scene: PalaceScene.palaceCourtyard,
      body: Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.vpn_key_outlined,
                      size: 46,
                      color: RoyalTheme.brightGold,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Enter Room Code',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: RoyalTheme.creamText,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Ask the room host for their 6-character royal invite code.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: RoyalTheme.mutedLavender,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (online.connectionStatus !=
                            OnlineConnectionStatus.disconnected ||
                        _isJoining) ...[
                      Center(
                        child: OnlineConnectionPill(
                          status: online.connectionStatus,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (_isJoining) ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: RoyalTheme.brightGold,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Connecting to Royal Server...',
                              style: TextStyle(
                                color: RoyalTheme.creamText,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: RoyalTheme.crimsonAlert.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RoyalTheme.crimsonAlert),
                        ),
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: RoyalTheme.creamText,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextField(
                      key: const ValueKey('join_room_code_field'),
                      controller: _codeController,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                      ],
                      onSubmitted: (_) => _joinRoom(),
                      style: const TextStyle(
                        color: RoyalTheme.brightGold,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 6,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'RR7K2P',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 18),
                    RoyalPrimaryButton(
                      key: const ValueKey('join_room_submit_button'),
                      label: _isJoining ? 'Joining...' : 'Join Room',
                      icon: Icons.login_rounded,
                      onPressed: _isJoining ? null : _joinRoom,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
