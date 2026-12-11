import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/controllers/account_controller.dart';
import '../../core/models/auth_state_data.dart';
import '../../shared/widgets/royal_crest_header.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Royal login screen offering exclusively two sign-in paths:
/// 1. Login with Google
/// 2. Play as Guest (instant offline Pass & Play)
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? _errorMessage;
  bool _isSubmitting = false;
  bool _navigatedHome = false;
  AccountController? _accountController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final currentController = AccountScope.of(context);
    if (_accountController != currentController) {
      _accountController?.removeListener(_onAccountChanged);
      _accountController = currentController;
      _accountController?.addListener(_onAccountChanged);
    }
  }

  void _onAccountChanged() {
    final controller = _accountController;
    if (!mounted || controller == null || _navigatedHome) return;
    if (controller.isAuthenticated) {
      _navigateToFrontPage(controller.profile?.displayName ?? 'Royal Player');
    }
  }

  @override
  void dispose() {
    _accountController?.removeListener(_onAccountChanged);
    super.dispose();
  }

  void _navigateToFrontPage(String welcomeName) {
    if (!mounted || _navigatedHome) return;
    _navigatedHome = true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Welcome, $welcomeName!'),
        backgroundColor: const Color(0xFF1B5E20),
      ),
    );
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.home,
      (route) => false,
    );
  }

  Future<void> _handleGoogleLogin() async {
    setState(() {
      _errorMessage = null;
      _isSubmitting = true;
    });

    final gameController = GameScope.of(context);
    gameController.playUiClick();

    final accountController = AccountScope.of(context);
    final AuthResult result = await accountController.signInWithGoogle();

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.isSuccess) {
      if (result.profile != null || accountController.isAuthenticated) {
        _navigateToFrontPage(
          result.profile?.displayName ??
              accountController.profile?.displayName ??
              'Player',
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Opening Google sign-in...'),
            backgroundColor: Color(0xFF3E1F57),
          ),
        );
      }
    } else {
      setState(() {
        _errorMessage =
            result.errorMessage ?? 'Google login failed. Please try again.';
      });
    }
  }

  void _handlePlayAsGuest() {
    final gameController = GameScope.of(context);
    gameController.playUiClick();

    final accountController = AccountScope.of(context);
    accountController.continueAsGuest();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Playing as Royal Guest. Local Pass & Play is active!'),
        backgroundColor: Color(0xFF3E1F57),
      ),
    );

    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.home,
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return RoyalScaffold(
      title: 'Player Login',
      scene: PalaceScene.nightPalace,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: RoyalTheme.royalGold.withValues(alpha: 0.45),
                  width: 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 28,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Transparent Royal Crest Title (no background box)
                    const Center(
                      child: RoyalCrestHeader(scale: 1.0),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Royal Palace Entrance',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: RoyalTheme.creamText,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Sign in with Google to save your royal profile, or enter immediately as a guest.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: RoyalTheme.mutedLavender,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Error or Offline Notice Banner
                    if (_errorMessage != null) ...[
                      if (_errorMessage!
                          .contains('Supabase is not configured')) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C124D),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: RoyalTheme.royalGold,
                              width: 1.5,
                            ),
                          ),
                          child: const Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    color: RoyalTheme.brightGold,
                                    size: 20,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Cloud Backend Not Connected Yet',
                                      style: TextStyle(
                                        color: RoyalTheme.brightGold,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Google sign-in requires Supabase credentials. Tap "Play as Guest" below to play offline right now.',
                                style: TextStyle(
                                  color: RoyalTheme.creamText,
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: RoyalTheme.crimsonAlert.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: RoyalTheme.crimsonAlert),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: RoyalTheme.crimsonAlert,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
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
                      ],
                      const SizedBox(height: 18),
                    ],

                    // Option 1: Login with Google
                    ElevatedButton(
                      key: const ValueKey('login_google_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1F1F1F),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(
                            color: Color(0xFFDADCE0),
                            width: 1,
                          ),
                        ),
                      ),
                      onPressed: _isSubmitting ? null : _handleGoogleLogin,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (_isSubmitting) ...[
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Color(0xFF1F1F1F),
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Text(
                              'Connecting to Google...',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F1F1F),
                              ),
                            ),
                          ] else ...[
                            const _GoogleGLogo(size: 22),
                            const SizedBox(width: 10),
                            const Text(
                              'Login with Google',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1F1F1F),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Divider
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: RoyalTheme.royalGold.withValues(alpha: 0.35),
                            thickness: 1,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR',
                            style: TextStyle(
                              color: RoyalTheme.royalGold.withValues(alpha: 0.85),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: RoyalTheme.royalGold.withValues(alpha: 0.35),
                            thickness: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Option 2: Play as Guest
                    ElevatedButton.icon(
                      key: const ValueKey('play_as_guest_button'),
                      icon: const Icon(
                        Icons.play_circle_fill_rounded,
                        size: 22,
                        color: RoyalTheme.brightGold,
                      ),
                      label: const Text(
                        'Play as Guest',
                        key: ValueKey('continue_as_guest_button'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2C124D),
                        foregroundColor: RoyalTheme.brightGold,
                        side: const BorderSide(
                          color: RoyalTheme.royalGold,
                          width: 1.5,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _isSubmitting ? null : _handlePlayAsGuest,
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

class _GoogleGLogo extends StatelessWidget {
  const _GoogleGLogo({this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleGPainter(),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final strokeWidth = size.width * 0.21;
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Red (top-left through top-right)
    canvas.drawArc(
      rect,
      -0.82 * math.pi,
      0.57 * math.pi,
      false,
      arcPaint(const Color(0xFFEA4335)),
    );

    // Yellow (left)
    canvas.drawArc(
      rect,
      0.82 * math.pi,
      0.38 * math.pi,
      false,
      arcPaint(const Color(0xFFFBBC05)),
    );

    // Green (bottom)
    canvas.drawArc(
      rect,
      0.24 * math.pi,
      0.60 * math.pi,
      false,
      arcPaint(const Color(0xFF34A853)),
    );

    // Blue (bottom-right curve up to middle bar)
    canvas.drawArc(
      rect,
      -0.02 * math.pi,
      0.30 * math.pi,
      false,
      arcPaint(const Color(0xFF4285F4)),
    );

    // Blue horizontal crossbar from center toward right edge
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    final barHeight = strokeWidth * 0.96;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx,
        center.dy - barHeight / 2,
        radius + strokeWidth / 2,
        barHeight,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
