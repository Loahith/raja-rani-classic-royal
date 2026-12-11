import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/game_constants.dart';
import '../../shared/widgets/royal_character_portrait.dart';

/// Adaptive layout coordinates for portrait mobile vs widescreen desktop Home UI.
class _HomeLayoutSpec {
  const _HomeLayoutSpec({
    required this.assetPath,
    required this.crownCenterY,
    required this.playCenterY,
    required this.howToPlayCenterY,
    required this.isWide,
  });

  final String assetPath;
  final double crownCenterY;
  final double playCenterY;
  final double howToPlayCenterY;
  final bool isWide;

  static const _HomeLayoutSpec portrait = _HomeLayoutSpec(
    assetPath: AppAssets.homeBgPortrait,
    crownCenterY: 0.125,
    playCenterY: 0.676,
    howToPlayCenterY: 0.877,
    isWide: false,
  );

  static const _HomeLayoutSpec wide = _HomeLayoutSpec(
    assetPath: AppAssets.homeBgWide,
    crownCenterY: 0.105,
    playCenterY: 0.745,
    howToPlayCenterY: 0.898,
    isWide: true,
  );
}

/// Stage 2 Home Screen adapting automatically between portrait mobile and
/// widescreen desktop royal palace layouts with real clickable buttons.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _glowController;
  late final AnimationController _introController;

  bool _didInitMediaDeps = false;

  @override
  void initState() {
    super.initState();
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    );
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (reducedMotion) {
      _glowController.stop();
      _introController.value = 1.0;
    } else {
      if (!_glowController.isAnimating) {
        _glowController.repeat();
      }
      if (!_introController.isCompleted && !_introController.isAnimating) {
        _introController.forward();
      }
    }
    if (!_didInitMediaDeps) {
      _didInitMediaDeps = true;
      precacheImage(const AssetImage(AppAssets.cardBackArtwork), context)
          .catchError((_) {});
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);

    return Semantics(
      label: GameConstants.gameTitle,
      child: Scaffold(
        backgroundColor: RoyalTheme.deepPurple,
        body: FadeTransition(
          opacity: CurvedAnimation(
            parent: _introController,
            curve: Curves.easeOut,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              final isWide = h > 0 && (w / h) > 0.85;
              final spec =
                  isWide ? _HomeLayoutSpec.wide : _HomeLayoutSpec.portrait;

              final settingsSize = isWide
                  ? (h * 0.088).clamp(38.0, 56.0)
                  : (w * 0.102).clamp(38.0, 58.0);
              final settingsTop = isWide
                  ? (h * 0.028).clamp(10.0, 28.0)
                  : (h * 0.026).clamp(10.0, 28.0);
              final settingsRight = isWide
                  ? (w * 0.032).clamp(12.0, 44.0)
                  : (w * 0.050).clamp(14.0, 34.0);

              final playWidth = isWide
                  ? (w * 0.37).clamp(240.0, 460.0)
                  : (w * 0.70).clamp(220.0, 420.0);
              final playHeight = isWide
                  ? (playWidth / 4.1).clamp(54.0, (h * 0.16).clamp(54.0, 108.0))
                  : (playWidth / 3.9).clamp(56.0, (h * 0.11).clamp(56.0, 102.0));

              final howWidth = isWide
                  ? (w * 0.20).clamp(164.0, 240.0)
                  : (w * 0.44).clamp(160.0, 250.0);
              final howHeight = (howWidth / 4.4).clamp(36.0, 56.0);

              final onlineWidth = isWide
                  ? (w * 0.22).clamp(174.0, 250.0)
                  : (w * 0.56).clamp(190.0, 290.0);
              final onlineHeight = howHeight;
              final onlineGap = 14.0;
              final combinedBottomWidth = onlineWidth + onlineGap + howWidth;
              final onlineLeft = isWide
                  ? (w - combinedBottomWidth) / 2
                  : (w - onlineWidth) / 2;
              final onlineTop = isWide
                  ? h * spec.howToPlayCenterY - onlineHeight / 2
                  : h * 0.778 - onlineHeight / 2;
              final howLeft = isWide
                  ? onlineLeft + onlineWidth + onlineGap
                  : (w - howWidth) / 2;

              return Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    spec.assetPath,
                    key: const ValueKey('home_front_artwork'),
                    width: w,
                    height: h,
                    fit: BoxFit.fill,
                  ),

                  // Subtle ambient royal shimmer behind the palace crown & CTA
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _glowController,
                      builder: (context, _) {
                        final pulse = 0.5 +
                            0.5 *
                                math.sin(
                                  _glowController.value * 2 * math.pi,
                                );
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            Positioned(
                              left: w * 0.25,
                              top: h * (spec.crownCenterY - 0.08),
                              width: w * 0.50,
                              height: h * 0.16,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    colors: [
                                      RoyalTheme.royalGold.withValues(
                                        alpha: 0.06 + 0.06 * pulse,
                                      ),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: (w - playWidth * 1.16) / 2,
                              top: h * spec.playCenterY - playHeight * 0.72,
                              width: playWidth * 1.16,
                              height: playHeight * 1.44,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    colors: [
                                      RoyalTheme.brightGold.withValues(
                                        alpha: 0.14 + 0.10 * pulse,
                                      ),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  // Top-left Account / Profile Pill button
                  Positioned(
                    top: settingsTop,
                    left: settingsRight,
                    height: settingsSize,
                    child: _RoyalAccountHomeBadge(
                      size: settingsSize,
                      onTap: () {
                        controller.playUiClick();
                        final account = AccountScope.of(context);
                        if (account.isAuthenticated) {
                          Navigator.pushNamed(context, AppRoutes.profile);
                        } else {
                          Navigator.pushNamed(context, AppRoutes.login);
                        }
                      },
                    ),
                  ),

                  // Top-right Settings circle button
                  Positioned(
                    top: settingsTop,
                    right: settingsRight,
                    width: settingsSize,
                    height: settingsSize,
                    child: _RoyalSettingsButton(
                      buttonKey: const ValueKey('home_settings_button'),
                      size: settingsSize,
                      onTap: () {
                        controller.playUiClick();
                        Navigator.pushNamed(context, AppRoutes.settings);
                      },
                    ),
                  ),

                  // Center Play Game ornate cartouche button
                  Positioned(
                    left: (w - playWidth) / 2,
                    top: h * spec.playCenterY - playHeight / 2,
                    width: playWidth,
                    height: playHeight,
                    child: _RoyalPlayPlaqueButton(
                      buttonKey: const ValueKey('home_play_button'),
                      width: playWidth,
                      height: playHeight,
                      onTap: () {
                        controller.playUiClick();
                        Navigator.pushNamed(context, AppRoutes.playerSetup);
                      },
                    ),
                  ),

                  // Online Multiplayer plum-gold pill button
                  Positioned(
                    left: onlineLeft,
                    top: onlineTop,
                    width: onlineWidth,
                    height: onlineHeight,
                    child: _RoyalPillActionButton(
                      buttonKey: const ValueKey('home_online_button'),
                      height: onlineHeight,
                      label: 'Play Online',
                      leading: Icon(
                        Icons.public_rounded,
                        size: (onlineHeight * 0.46).clamp(15.0, 22.0),
                        color: const Color(0xFFFFF1B8),
                      ),
                      onTap: () {
                        controller.playUiClick();
                        Navigator.pushNamed(context, AppRoutes.onlineMenu);
                      },
                    ),
                  ),

                  // Bottom How to Play plum-gold pill button
                  Positioned(
                    left: howLeft,
                    top: h * spec.howToPlayCenterY - howHeight / 2,
                    width: howWidth,
                    height: howHeight,
                    child: _RoyalPillActionButton(
                      buttonKey: const ValueKey('home_how_to_play_button'),
                      height: howHeight,
                      label: 'How to Play',
                      leading: CustomPaint(
                        size: Size.square((howHeight * 0.44).clamp(15.0, 22.0)),
                        painter: const _QuestionBadgePainter(),
                      ),
                      onTap: () {
                        controller.playUiClick();
                        Navigator.pushNamed(context, AppRoutes.howToPlay);
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Shared hover/press tactile wrapper for all Home screen buttons.
class _InteractiveRoyalButton extends StatefulWidget {
  const _InteractiveRoyalButton({
    required this.buttonKey,
    required this.label,
    required this.shape,
    required this.onTap,
    required this.builder,
  });

  final Key buttonKey;
  final String label;
  final OutlinedBorder shape;
  final VoidCallback onTap;
  final Widget Function(BuildContext context, bool isHovered, bool isPressed)
      builder;

  @override
  State<_InteractiveRoyalButton> createState() =>
      _InteractiveRoyalButtonState();
}

class _InteractiveRoyalButtonState extends State<_InteractiveRoyalButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _isPressed ? 0.94 : (_isHovered ? 1.04 : 1.0);

    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          child: Stack(
            fit: StackFit.expand,
            children: [
              widget.builder(context, _isHovered, _isPressed),
              Material(
                type: MaterialType.transparency,
                shape: widget.shape,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: widget.buttonKey,
                  customBorder: widget.shape,
                  splashColor: RoyalTheme.brightGold.withValues(alpha: 0.30),
                  highlightColor: RoyalTheme.royalGold.withValues(alpha: 0.16),
                  onTapDown: (_) => setState(() => _isPressed = true),
                  onTapUp: (_) => setState(() => _isPressed = false),
                  onTapCancel: () => setState(() => _isPressed = false),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onTap();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ornate gold cartouche Play Game button matching the royal plaque reference.
class _RoyalPlayPlaqueButton extends StatelessWidget {
  const _RoyalPlayPlaqueButton({
    required this.buttonKey,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final Key buttonKey;
  final double width;
  final double height;
  final VoidCallback onTap;

  static const _plaqueShape = _OrnatePlaqueShape();

  @override
  Widget build(BuildContext context) {
    final fontSize = (height * 0.34).clamp(18.0, 31.0);
    final iconSize = (height * 0.44).clamp(22.0, 40.0);

    return _InteractiveRoyalButton(
      buttonKey: buttonKey,
      label: 'Play Game',
      shape: _plaqueShape,
      onTap: onTap,
      builder: (context, isHovered, isPressed) {
        return CustomPaint(
          painter: _OrnatePlaquePainter(
            isHovered: isHovered,
            isPressed: isPressed,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: width * 0.14,
              vertical: height * 0.12,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomPaint(
                    size: Size(iconSize * 0.85, iconSize),
                    painter: const _RoundedPlayTrianglePainter(
                      color: Color(0xFF3E1254),
                    ),
                  ),
                  SizedBox(width: width * 0.025),
                  Text(
                    'Play Game',
                    style: TextStyle(
                      color: const Color(0xFF3E1254),
                      fontSize: fontSize,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'Georgia',
                      fontFamilyFallback: const ['Times New Roman', 'serif'],
                      letterSpacing: 0.4,
                      shadows: const [
                        Shadow(
                          color: Color(0x99FFF7D6),
                          offset: Offset(0, 1),
                          blurRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Top-right circular plum-and-gold beveled Settings button.
class _RoyalSettingsButton extends StatelessWidget {
  const _RoyalSettingsButton({
    required this.buttonKey,
    required this.size,
    required this.onTap,
  });

  final Key buttonKey;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _InteractiveRoyalButton(
      buttonKey: buttonKey,
      label: 'Settings',
      shape: const CircleBorder(),
      onTap: onTap,
      builder: (context, isHovered, isPressed) {
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFFF1AE),
                Color(0xFFE6B44C),
                Color(0xFFA96B1E),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isPressed ? 0.35 : 0.55),
                blurRadius: isPressed ? 6 : 12,
                offset: Offset(0, isPressed ? 2 : 4),
              ),
              if (isHovered)
                BoxShadow(
                  color: RoyalTheme.brightGold.withValues(alpha: 0.55),
                  blurRadius: 14,
                  spreadRadius: 1.5,
                ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all((size * 0.065).clamp(2.0, 4.0)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(0, -0.35),
                  radius: 0.95,
                  colors: [
                    isHovered
                        ? const Color(0xFF6B2B78)
                        : const Color(0xFF561F63),
                    const Color(0xFF310D3B),
                  ],
                ),
                border: Border.all(
                  color: const Color(0x88FFF0AD),
                  width: 1.0,
                ),
              ),
              child: Center(
                child: CustomPaint(
                  size: Size.square(size * 0.58),
                  painter: const _SettingsGearPainter(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Bottom pill plum-and-gold beveled How to Play button.
class _RoyalPillActionButton extends StatelessWidget {
  const _RoyalPillActionButton({
    required this.buttonKey,
    required this.height,
    required this.label,
    required this.leading,
    required this.onTap,
  });

  final Key buttonKey;
  final double height;
  final String label;
  final Widget leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fontSize = (height * 0.38).clamp(13.0, 19.0);

    return _InteractiveRoyalButton(
      buttonKey: buttonKey,
      label: label,
      shape: const StadiumBorder(),
      onTap: onTap,
      builder: (context, isHovered, isPressed) {
        return DecoratedBox(
          decoration: ShapeDecoration(
            shape: const StadiumBorder(),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFFFF0A8),
                Color(0xFFE0AC44),
                Color(0xFF9F631A),
              ],
            ),
            shadows: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isPressed ? 0.35 : 0.55),
                blurRadius: isPressed ? 6 : 12,
                offset: Offset(0, isPressed ? 2 : 4),
              ),
              if (isHovered)
                BoxShadow(
                  color: RoyalTheme.brightGold.withValues(alpha: 0.48),
                  blurRadius: 14,
                  spreadRadius: 1.5,
                ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(2.2),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: const StadiumBorder(
                  side: BorderSide(color: Color(0x66FFF0B5), width: 0.8),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    isHovered
                        ? const Color(0xFF6B2A78)
                        : const Color(0xFF5A2166),
                    const Color(0xFF3E1349),
                    const Color(0xFF2B0A33),
                  ],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: height * 0.36),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      leading,
                      SizedBox(width: height * 0.22),
                      Text(
                        label,
                        style: TextStyle(
                          color: const Color(0xFFFFF1B8),
                          fontSize: fontSize,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Georgia',
                          fontFamilyFallback: const [
                            'Times New Roman',
                            'serif',
                          ],
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Custom pointed Indian royal cartouche shape matching the Play Game plaque.
class _OrnatePlaqueShape extends OutlinedBorder {
  const _OrnatePlaqueShape({super.side});

  @override
  OutlinedBorder copyWith({BorderSide? side}) =>
      _OrnatePlaqueShape(side: side ?? this.side);

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect.deflate(side.width), textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final l = rect.left;
    final t = rect.top;
    final r = rect.right;
    final b = rect.bottom;
    final w = rect.width;
    final h = rect.height;
    final midY = t + h * 0.5;

    return Path()
      ..moveTo(l, midY)
      ..cubicTo(
        l + w * 0.045,
        midY - h * 0.08,
        l + w * 0.055,
        t + h * 0.10,
        l + w * 0.125,
        t + h * 0.06,
      )
      ..quadraticBezierTo(l + w * 0.19, t, l + w * 0.25, t)
      ..lineTo(r - w * 0.25, t)
      ..quadraticBezierTo(r - w * 0.19, t, r - w * 0.125, t + h * 0.06)
      ..cubicTo(
        r - w * 0.055,
        t + h * 0.10,
        r - w * 0.045,
        midY - h * 0.08,
        r,
        midY,
      )
      ..cubicTo(
        r - w * 0.045,
        midY + h * 0.08,
        r - w * 0.055,
        b - h * 0.10,
        r - w * 0.125,
        b - h * 0.06,
      )
      ..quadraticBezierTo(r - w * 0.19, b, r - w * 0.25, b)
      ..lineTo(l + w * 0.25, b)
      ..quadraticBezierTo(l + w * 0.19, b, l + w * 0.125, b - h * 0.06)
      ..cubicTo(
        l + w * 0.055,
        b - h * 0.10,
        l + w * 0.045,
        midY + h * 0.08,
        l,
        midY,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(getOuterPath(rect), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) => _OrnatePlaqueShape(side: side.scale(t));
}

class _OrnatePlaquePainter extends CustomPainter {
  const _OrnatePlaquePainter({
    required this.isHovered,
    required this.isPressed,
  });

  final bool isHovered;
  final bool isPressed;

  static const _shape = _OrnatePlaqueShape();

  @override
  void paint(Canvas canvas, Size size) {
    final plaqueRect = Rect.fromLTWH(
      size.width * 0.015,
      size.height * 0.08,
      size.width * 0.97,
      size.height * 0.84,
    );
    final outerPath = _shape.getOuterPath(plaqueRect);

    // Warm drop shadow + hover glow
    canvas.drawShadow(
      outerPath.shift(Offset(0, isPressed ? 2 : 5)),
      Colors.black.withValues(alpha: 0.72),
      isPressed ? 6 : 12,
      true,
    );
    if (isHovered) {
      canvas.drawPath(
        outerPath,
        Paint()
          ..color = const Color(0x66FFE285)
          ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 10),
      );
    }

    // Metallic 3D gold outer bezel
    final outerRimPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFF4C0),
          Color(0xFFE5AD40),
          Color(0xFF9F6014),
          Color(0xFFF3C663),
        ],
        stops: [0.0, 0.35, 0.78, 1.0],
      ).createShader(plaqueRect);
    canvas.drawPath(outerPath, outerRimPaint);

    // Creamy-gold inner body fill
    final bodyRect = plaqueRect.deflate(size.height * 0.058);
    final bodyPath = _shape.getOuterPath(bodyRect);
    final bodyPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.15),
        radius: 1.15,
        colors: isHovered
            ? const [
                Color(0xFFFFFAE0),
                Color(0xFFFEE599),
                Color(0xFFEFB74E),
              ]
            : const [
                Color(0xFFFFF7D2),
                Color(0xFFFAD77F),
                Color(0xFFE7AA41),
              ],
      ).createShader(bodyRect);
    canvas.drawPath(bodyPath, bodyPaint);

    // Inner recessed gold border lines matching cartouche detail
    final insetRect = bodyRect.deflate(size.height * 0.055);
    final insetPath = _shape.getOuterPath(insetRect);
    canvas.drawPath(
      insetPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFB37421),
    );
    canvas.drawPath(
      _shape.getOuterPath(insetRect.deflate(2.2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xCCFFF4C4),
    );

    // Left, right, top, and bottom gold diamond finials
    final midY = plaqueRect.center.dy;
    final midX = plaqueRect.center.dx;
    final tipW = size.height * 0.24;
    final tipH = size.height * 0.14;
    _drawDiamondFinial(
      canvas,
      Offset(plaqueRect.left + tipW * 0.45, midY),
      tipW * 0.55,
      tipH * 0.85,
    );
    _drawDiamondFinial(
      canvas,
      Offset(plaqueRect.right - tipW * 0.45, midY),
      tipW * 0.55,
      tipH * 0.85,
    );
    _drawDiamondFinial(
      canvas,
      Offset(midX, plaqueRect.top),
      size.height * 0.11,
      size.height * 0.095,
    );
    _drawDiamondFinial(
      canvas,
      Offset(midX, plaqueRect.bottom),
      size.height * 0.12,
      size.height * 0.10,
    );
  }

  void _drawDiamondFinial(Canvas canvas, Offset center, double rx, double ry) {
    final diamond = Path()
      ..moveTo(center.dx, center.dy - ry)
      ..lineTo(center.dx + rx, center.dy)
      ..lineTo(center.dx, center.dy + ry)
      ..lineTo(center.dx - rx, center.dy)
      ..close();
    final rect = Rect.fromCenter(center: center, width: rx * 2, height: ry * 2);
    canvas.drawPath(
      diamond,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFF7CA),
            Color(0xFFF2BE54),
            Color(0xFFA76718),
          ],
        ).createShader(rect),
    );
    canvas.drawPath(
      diamond,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = const Color(0xAAFFEBA0),
    );
  }

  @override
  bool shouldRepaint(covariant _OrnatePlaquePainter oldDelegate) =>
      oldDelegate.isHovered != isHovered || oldDelegate.isPressed != isPressed;
}

class _RoundedPlayTrianglePainter extends CustomPainter {
  const _RoundedPlayTrianglePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final p1 = Offset(w * 0.12, h * 0.12);
    final p2 = Offset(w * 0.90, h * 0.50);
    final p3 = Offset(w * 0.12, h * 0.88);

    final path = Path()
      ..moveTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..lineTo(p3.dx, p3.dy)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.18
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RoundedPlayTrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Crisp vector metallic cream-gold 8-tooth gear logo for the Settings button.
class _SettingsGearPainter extends CustomPainter {
  const _SettingsGearPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = math.min(size.width, size.height) * 0.46;
    final rootR = outerR * 0.72;
    final holeR = outerR * 0.34;
    const teeth = 8;

    final gear = Path()..fillType = PathFillType.evenOdd;
    final step = (2 * math.pi) / teeth;
    for (var i = 0; i < teeth; i++) {
      final base = i * step - math.pi / 2;
      final a0 = base - step * 0.30;
      final a1 = base - step * 0.17;
      final a2 = base + step * 0.17;
      final a3 = base + step * 0.30;
      final p0 = Offset(center.dx + rootR * math.cos(a0), center.dy + rootR * math.sin(a0));
      final p1 = Offset(center.dx + outerR * math.cos(a1), center.dy + outerR * math.sin(a1));
      final p2 = Offset(center.dx + outerR * math.cos(a2), center.dy + outerR * math.sin(a2));
      final p3 = Offset(center.dx + rootR * math.cos(a3), center.dy + rootR * math.sin(a3));
      if (i == 0) {
        gear.moveTo(p0.dx, p0.dy);
      } else {
        gear.lineTo(p0.dx, p0.dy);
      }
      gear
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy);
    }
    gear.close();
    gear.addOval(Rect.fromCircle(center: center, radius: holeR));

    final rect = Rect.fromCircle(center: center, radius: outerR);
    canvas.drawShadow(gear.shift(const Offset(0, 1.2)), Colors.black87, 3, true);
    canvas.drawPath(
      gear,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFFF8D6),
            Color(0xFFFFE594),
            Color(0xFFE0A93E),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SettingsGearPainter oldDelegate) => false;
}

/// Crisp vector cream-gold '?' emblem for the How to Play pill button.
class _QuestionBadgePainter extends CustomPainter {
  const _QuestionBadgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.46;
    final rect = Rect.fromCircle(center: center, radius: r);

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFFF8D6),
            Color(0xFFFFE594),
            Color(0xFFE0A93E),
          ],
        ).createShader(rect),
    );

    final qPaint = Paint()
      ..color = const Color(0xFF3E1254)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.25
      ..strokeCap = StrokeCap.round;

    final qPath = Path()
      ..moveTo(center.dx - r * 0.28, center.dy - r * 0.24)
      ..cubicTo(
        center.dx - r * 0.28,
        center.dy - r * 0.62,
        center.dx + r * 0.34,
        center.dy - r * 0.62,
        center.dx + r * 0.32,
        center.dy - r * 0.22,
      )
      ..cubicTo(
        center.dx + r * 0.30,
        center.dy + r * 0.02,
        center.dx,
        center.dy + r * 0.02,
        center.dx,
        center.dy + r * 0.22,
      );
    canvas.drawPath(qPath, qPaint);
    canvas.drawCircle(
      Offset(center.dx, center.dy + r * 0.50),
      r * 0.135,
      Paint()..color = const Color(0xFF3E1254),
    );
  }

  @override
  bool shouldRepaint(covariant _QuestionBadgePainter oldDelegate) => false;
}

/// Ornate pill badge on Home Screen displaying guest status or authenticated player profile.
class _RoyalAccountHomeBadge extends StatelessWidget {
  const _RoyalAccountHomeBadge({
    required this.size,
    required this.onTap,
  });

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final account = AccountScope.of(context);
    final isAuthenticated = account.isAuthenticated;
    final profile = account.profile;

    return Semantics(
      button: true,
      label: isAuthenticated
          ? 'Profile: ${profile?.displayName}'
          : 'Account Login / Guest Mode',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey('home_account_badge'),
          borderRadius: BorderRadius.circular(size / 2),
          onTap: onTap,
          child: Container(
            height: size,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(size / 2),
              border: Border.all(
                color: isAuthenticated
                    ? RoyalTheme.brightGold
                    : RoyalTheme.royalGold.withValues(alpha: 0.70),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isAuthenticated
                          ? RoyalTheme.brightGold
                          : RoyalTheme.royalGold)
                      .withValues(alpha: 0.3),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isAuthenticated)
                  RoyalCharacterPortrait(
                    avatarId: profile?.avatarId ?? 'raja',
                    size: size - 10,
                    isHighlighted: true,
                  )
                else
                  Icon(
                    Icons.account_circle_outlined,
                    size: size - 12,
                    color: RoyalTheme.brightGold,
                  ),
                const SizedBox(width: 8),
                Text(
                  isAuthenticated
                      ? (profile?.displayName ?? 'Player')
                      : 'Log In',
                  style: const TextStyle(
                    color: RoyalTheme.creamText,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
