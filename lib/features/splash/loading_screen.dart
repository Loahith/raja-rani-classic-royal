import 'dart:async';
import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/controllers/account_controller.dart';
import '../../core/models/auth_state_data.dart';
import '../../shared/widgets/palace_backdrop.dart';

/// Royal Loading / Splash screen that boots the application, initializes
/// controllers, restores credentials, and routes to either [HomeScreen] (if authenticated)
/// or [LoginScreen] (if guest / unauthenticated).
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({
    super.key,
    this.splashDuration = const Duration(seconds: 3),
  });

  /// Duration to display the royal splash presentation before routing.
  final Duration splashDuration;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  Timer? _routeTimer;
  Timer? _maxWaitTimer;
  int _messageIndex = 0;
  Timer? _messageTimer;
  bool _minSplashElapsed = false;
  bool _hasRouted = false;
  AccountController? _accountController;

  static const List<String> _loadingPhrases = [
    'Preparing the Royal Court...',
    'Restoring Royal Credentials...',
    'Arranging the Royal Chits...',
    'Entering the Palace Gates...',
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _messageTimer = Timer.periodic(const Duration(milliseconds: 450), (_) {
      if (mounted) {
        setState(() {
          _messageIndex = (_messageIndex + 1) % _loadingPhrases.length;
        });
      }
    });

    _scheduleNavigation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AccountScope.of(context);
    if (_accountController != controller) {
      _accountController?.removeListener(_tryRoute);
      _accountController = controller;
      _accountController?.addListener(_tryRoute);
    }
  }

  void _scheduleNavigation() {
    _routeTimer = Timer(widget.splashDuration, () {
      _minSplashElapsed = true;
      _tryRoute();
    });
    _maxWaitTimer = Timer(widget.splashDuration + const Duration(seconds: 4), () {
      _minSplashElapsed = true;
      _routeNow();
    });
  }

  void _tryRoute() {
    if (!mounted || !_minSplashElapsed || _hasRouted) return;
    final controller = _accountController ?? AccountScope.of(context);
    if (controller.state.status == AuthStatus.initial) {
      return;
    }
    _routeNow();
  }

  void _routeNow() {
    if (!mounted || _hasRouted) return;
    _hasRouted = true;
    _routeTimer?.cancel();
    _maxWaitTimer?.cancel();
    final accountController = _accountController ?? AccountScope.of(context);

    // If already logged in, navigate straight to front page.
    // Otherwise, navigate to the login page as requested.
    if (accountController.isAuthenticated) {
      Navigator.pushReplacementNamed(context, AppRoutes.home);
    } else {
      Navigator.pushReplacementNamed(context, AppRoutes.login);
    }
  }

  @override
  void dispose() {
    _accountController?.removeListener(_tryRoute);
    _routeTimer?.cancel();
    _maxWaitTimer?.cancel();
    _messageTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isPortrait = size.height >= size.width;
    final loadingAsset =
        isPortrait ? AppAssets.loadingBgMobile : AppAssets.loadingBgWide;

    return Scaffold(
      backgroundColor: const Color(0xFF030008),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            loadingAsset,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
            filterQuality: FilterQuality.high,
            errorBuilder: (context, error, stackTrace) => const PalaceBackdrop(
              scene: PalaceScene.nightPalace,
              scrimOpacity: 0.35,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Color(0xBB030008),
                ],
                stops: [0.0, 0.68, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, child) {
                          final opacity = 0.85 + (_pulseController.value * 0.15);
                          return Opacity(opacity: opacity, child: child);
                        },
                        child: const Text(
                          'RAJA RANI : CLASSIC ROYAL',
                          key: ValueKey('splash_title'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: RoyalTheme.brightGold,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.8,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 10),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: 240,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: const LinearProgressIndicator(
                            key: ValueKey('splash_loading_indicator'),
                            minHeight: 7,
                            backgroundColor: Color(0x66081430),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Color(0xFF00E5FF),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: Text(
                          _loadingPhrases[_messageIndex],
                          key: ValueKey('splash_phrase_$_messageIndex'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RoyalTheme.creamText,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 8),
                            ],
                          ),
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
    );
  }
}
