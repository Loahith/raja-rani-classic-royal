import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/character_expression.dart';
import '../../core/models/role.dart';
import 'role_badge.dart';
import 'royal_character_portrait.dart';

/// Decorative face-down folded chit card with shuffle entrance and lift highlight.
class FoldedChitTile extends StatefulWidget {
  const FoldedChitTile({
    super.key,
    required this.chitIndex,
    required this.isTaken,
    required this.isSelected,
    required this.onTap,
  });

  final int chitIndex;
  final bool isTaken;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  State<FoldedChitTile> createState() => _FoldedChitTileState();
}

class _FoldedChitTileState extends State<FoldedChitTile> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final lifted = !widget.isTaken && (widget.isSelected || _isHovered);
    final reducedMotion = MediaQuery.disableAnimationsOf(context);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: reducedMotion
          ? Duration.zero
          : Duration(milliseconds: 280 + (widget.chitIndex * 55)),
      curve: Curves.easeOutBack,
      builder: (context, anim, child) {
        final wobble = (1.0 - anim) * (widget.chitIndex.isEven ? -0.08 : 0.08);
        return Transform.translate(
          offset: Offset(0, (1.0 - anim) * 18),
          child: Transform.rotate(
            angle: wobble,
            child: Opacity(opacity: anim.clamp(0.0, 1.0), child: child),
          ),
        );
      },
      child: MouseRegion(
        cursor: widget.isTaken
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: AnimatedScale(
          scale: lifted ? 1.04 : 1.0,
          duration: const Duration(milliseconds: 150),
          child: InkWell(
            key: ValueKey('chit_card_${widget.chitIndex}'),
            borderRadius: BorderRadius.circular(18),
            onTap: widget.isTaken ? null : widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: RoyalTheme.deepPurple,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: widget.isTaken
                      ? RoyalTheme.mutedLavender.withValues(alpha: 0.28)
                      : RoyalTheme.brightGold,
                  width: widget.isTaken ? 1.2 : (lifted ? 2.8 : 2.0),
                ),
                boxShadow: !widget.isTaken && lifted
                    ? [
                        BoxShadow(
                          color: RoyalTheme.brightGold.withValues(alpha: 0.50),
                          blurRadius: 18,
                        ),
                      ]
                    : [
                        BoxShadow(
                          color: RoyalTheme.royalGold.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      AppAssets.cardBackArtwork,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF5D26A8), Color(0xFF331161)],
                          ),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_mosaic_rounded,
                          size: 36,
                          color: RoyalTheme.royalGold,
                        ),
                      ),
                    ),
                    if (widget.isTaken)
                      Container(
                        color: Colors.black.withValues(alpha: 0.65),
                        child: const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_rounded,
                                size: 28,
                                color: RoyalTheme.mutedLavender,
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Claimed',
                                style: TextStyle(
                                  color: RoyalTheme.mutedLavender,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: RoyalTheme.royalGold
                                    .withValues(alpha: 0.8),
                              ),
                            ),
                            child: Text(
                              'Chit ${widget.chitIndex + 1}',
                              style: const TextStyle(
                                color: RoyalTheme.royalGold,
                                fontWeight: FontWeight.w800,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ),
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

/// Animated 3D flip card transitioning from a sealed face-down chit to an open role card.
class FlipRevealChitCard extends StatelessWidget {
  const FlipRevealChitCard({
    super.key,
    required this.isRevealed,
    required this.front,
    required this.back,
  });

  final bool isRevealed;
  final Widget front;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: isRevealed ? 1.0 : 0.0),
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
      builder: (context, value, _) {
        final angle = value * math.pi;
        final showBack = angle >= math.pi / 2;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angle),
          child: showBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(math.pi),
                  child: back,
                )
              : front,
        );
      },
    );
  }
}

/// Ornamental royal role card showcasing the role's front card artwork,
/// optional personalized portrait inlay, and player label.
class RoyalRoleCard extends StatelessWidget {
  const RoyalRoleCard({
    super.key,
    required this.role,
    required this.playerName,
    this.expression = CharacterExpression.confident,
    this.customPortrait,
    this.width = 196,
    this.height = 351,
  });

  final RoleType role;
  final String playerName;
  final CharacterExpression expression;
  final ImageProvider? customPortrait;
  final double width;
  final double height;

  static const double cardAspectRatio = 571 / 1024;

  @override
  Widget build(BuildContext context) {
    final def = RoleCatalog.of(role);
    final resolvedPortrait = customPortrait ??
        CustomCardScope.maybeOf(context)?.activePortraitForRole(role);

    return Semantics(
      label: '${def.displayName} ${def.pointsLabel}',
      child: Column(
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
                  Icons.shield_rounded,
                  size: 13,
                  color: Color(0xFFFFDF72),
                ),
                const SizedBox(width: 6),
                Text(
                  playerName.toUpperCase(),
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
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFFF0A8), width: 2.4),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66FFD54F),
                  blurRadius: 26,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: RoyalCardFaceArtwork(
                role: role,
                expression: expression,
                customPortrait: resolvedPortrait,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders the genuine royal front card while optionally replacing ONLY the inner
/// Mughal arch portrait window with a custom photo or live crop preview widget.
class RoyalCardFaceArtwork extends StatelessWidget {
  const RoyalCardFaceArtwork({
    super.key,
    required this.role,
    this.expression = CharacterExpression.confident,
    this.customPortrait,
    this.customPortraitOverlay,
  });

  final RoleType role;
  final CharacterExpression expression;
  final ImageProvider? customPortrait;
  final Widget? customPortraitOverlay;

  @override
  Widget build(BuildContext context) {
    final def = RoleCatalog.of(role);
    final accent = RoleVisuals.colorFor(role);

    final baseCard = Image.asset(
      AppAssets.roleFrontCard(role),
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          gradient: RoyalTheme.royalCardGradient,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            RoyalCharacterPortrait(
              role: role,
              expression: expression,
              size: 72,
              isHighlighted: true,
            ),
            const SizedBox(height: 8),
            Text(
              def.displayName,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              def.pointsLabel,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: RoyalTheme.creamText,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );

    final hasCustomOverlay =
        customPortraitOverlay != null || customPortrait != null;
    if (!hasCustomOverlay) {
      return SizedBox.expand(child: baseCard);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardW = constraints.maxWidth;
        final cardH = constraints.maxHeight;

        return Stack(
          fit: StackFit.expand,
          children: [
            baseCard,
            // Custom photograph clipped cleanly inside the original Mughal arch window.
            ClipPath(
              clipper: const _MughalArchPortraitClipper(),
              child: customPortraitOverlay ??
                  Align(
                    alignment: const Alignment(0, 0.04),
                    child: FractionallySizedBox(
                      widthFactor: 0.72,
                      heightFactor: 0.54,
                      child: Image(
                        key: ValueKey('custom_portrait_${role.name}'),
                        image: customPortrait!,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
            ),
            IgnorePointer(
              child: CustomPaint(
                size: Size(cardW, cardH),
                painter: _MughalArchRimPainter(accent: accent),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Compact miniature card preview used on round results and custom decks.
class RoyalRoleCardThumbnail extends StatelessWidget {
  const RoyalRoleCardThumbnail({
    super.key,
    required this.role,
    this.customPortrait,
    this.width = 34,
    this.height = 60,
  });

  final RoleType role;
  final ImageProvider? customPortrait;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final resolved = customPortrait ??
        CustomCardScope.maybeOf(context)?.activePortraitForRole(role);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color: RoyalTheme.brightGold.withValues(alpha: 0.85),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
            blurRadius: 5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: RoyalCardFaceArtwork(
          role: role,
          customPortrait: resolved,
        ),
      ),
    );
  }
}

Path _buildMughalArchPath(Size size) {
  final w = size.width;
  final h = size.height;
  final left = w * 0.145;
  final right = w * 0.855;
  final top = h * 0.264;
  final shoulderY = h * 0.365;
  final bottom = h * 0.774;
  final midX = w * 0.50;

  return Path()
    ..moveTo(left, bottom)
    ..lineTo(left, shoulderY)
    ..cubicTo(
      left + (right - left) * 0.08,
      h * 0.305,
      midX - (right - left) * 0.14,
      h * 0.290,
      midX,
      top,
    )
    ..cubicTo(
      midX + (right - left) * 0.14,
      h * 0.290,
      right - (right - left) * 0.08,
      h * 0.305,
      right,
      shoulderY,
    )
    ..lineTo(right, bottom)
    ..close();
}

class _MughalArchPortraitClipper extends CustomClipper<Path> {
  const _MughalArchPortraitClipper();

  @override
  Path getClip(Size size) => _buildMughalArchPath(size);

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _MughalArchRimPainter extends CustomPainter {
  const _MughalArchRimPainter({required this.accent});

  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildMughalArchPath(size);
    final rimPaint = Paint()
      ..color = RoyalTheme.brightGold.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.010).clamp(0.9, 2.2);
    canvas.drawPath(path, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _MughalArchRimPainter oldDelegate) =>
      oldDelegate.accent != accent;
}
