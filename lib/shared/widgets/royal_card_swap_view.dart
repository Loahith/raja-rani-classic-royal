import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/player.dart';
import '../../core/models/role.dart';
import 'role_badge.dart';
import 'royal_character_portrait.dart';
import 'royal_chit_card.dart';

/// Unified cinematic card swap, auto-zoom to the new card, and interactive 3D flip.
///
/// 1. Phase 1 (Swap): Searcher and Guessed Player cards physically swap places.
/// 2. Phase 2 (Zoom): Opponent's card dissolves, and the newly received card smoothly
///    zooms into the center hero position.
/// 3. Phase 3 (Reveal): Player taps the zoomed card to flip in 3D and reveal their secret role.
class RoyalCardSwapAndZoomView extends StatefulWidget {
  const RoyalCardSwapAndZoomView({
    super.key,
    required this.searcher,
    required this.guessedPlayer,
    required this.searcherRole,
    required this.receivedRole,
    this.onSwapSound,
    this.onFlipSound,
    this.allowFlipReveal = true,
    this.revealRequested = false,
    this.onReadyToReveal,
    this.onCardRevealed,
  });

  final Player searcher;
  final Player guessedPlayer;
  final RoleType searcherRole;
  final RoleType receivedRole;
  final VoidCallback? onSwapSound;
  final VoidCallback? onFlipSound;
  final bool allowFlipReveal;
  final bool revealRequested;
  final VoidCallback? onReadyToReveal;
  final VoidCallback? onCardRevealed;

  @override
  State<RoyalCardSwapAndZoomView> createState() =>
      _RoyalCardSwapAndZoomViewState();
}

class _RoyalCardSwapAndZoomViewState extends State<RoyalCardSwapAndZoomView>
    with TickerProviderStateMixin {
  late final AnimationController _swapController;
  late final Animation<double> _swapAnimation;

  late final AnimationController _zoomController;
  late final Animation<double> _zoomAnimation;

  late final AnimationController _flipController;
  late final Animation<double> _flipAnimation;

  Timer? _zoomDelayTimer;
  bool _swapSoundPlayed = false;
  bool _isFlipped = false;

  @override
  void initState() {
    super.initState();

    // 1. Swap controller (duration 1200ms)
    _swapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _swapAnimation = CurvedAnimation(
      parent: _swapController,
      curve: Curves.easeInOutCubicEmphasized,
    );

    _swapController.addListener(() {
      if (_swapController.value >= 0.45 && !_swapSoundPlayed) {
        _swapSoundPlayed = true;
        widget.onSwapSound?.call();
      }
    });

    // 2. Zoom controller (duration 650ms, auto-triggers after swap completes)
    _zoomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _zoomAnimation = CurvedAnimation(
      parent: _zoomController,
      curve: Curves.easeOutBack,
    );

    _zoomController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onReadyToReveal?.call();
      }
    });

    _swapController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _zoomDelayTimer?.cancel();
        _zoomDelayTimer = Timer(const Duration(milliseconds: 180), () {
          if (mounted) {
            _zoomController.forward();
          }
        });
      }
    });

    // 3. 3D Flip controller (duration 480ms)
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );

    _flipAnimation = CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOutCubic,
    );

    // Auto-start the swap animation upon entering the screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _swapController.forward();
      }
    });
  }

  @override
  void didUpdateWidget(covariant RoyalCardSwapAndZoomView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.revealRequested &&
        !oldWidget.revealRequested &&
        widget.allowFlipReveal &&
        !_isFlipped) {
      _isFlipped = true;
      _flipController.forward();
      widget.onFlipSound?.call();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onCardRevealed?.call();
        }
      });
    }
  }

  @override
  void dispose() {
    _zoomDelayTimer?.cancel();
    _swapController.dispose();
    _zoomController.dispose();
    _flipController.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    widget.onFlipSound?.call();
    setState(() {
      _isFlipped = !_isFlipped;
      if (_isFlipped) {
        _flipController.forward();
        widget.onCardRevealed?.call();
      } else {
        _flipController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final searcherRoleDef = RoleCatalog.of(widget.searcherRole);
    final accent = RoleVisuals.colorFor(widget.receivedRole);
    final targetAvatarRole =
        widget.guessedPlayer.avatarRole ?? widget.receivedRole;
    final searcherAvatarRole =
        widget.searcher.avatarRole ?? widget.searcherRole;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        children: [
          // Dynamic Header: switches from Swap Players header to Private View New Card header
            AnimatedBuilder(
              animation: _zoomAnimation,
              builder: (context, _) {
                final zoomT = _zoomAnimation.value;
                if (zoomT > 0.45) {
                  return Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color:
                                  RoyalTheme.royalGold.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              color: RoyalTheme.brightGold,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            widget.allowFlipReveal
                                ? '${widget.searcher.name.toUpperCase()}: YOUR NEW CARD'
                                : '${widget.searcher.name.toUpperCase()}: CARD SEALED (AI)',
                            style: const TextStyle(
                              color: RoyalTheme.royalGold,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                }

                // Initial Swap Header
                return Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          RoyalCharacterPortrait(
                            role: searcherAvatarRole,
                            avatarId: widget.searcher.avatarId,
                            size: 40,
                            isHighlighted: true,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.searcher.name,
                                  style: const TextStyle(
                                    color: RoyalTheme.creamText,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  searcherRoleDef.displayName,
                                  style: const TextStyle(
                                    color: RoyalTheme.royalGold,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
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
                        color: Colors.black.withValues(alpha: 0.50),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: RoyalTheme.royalGold.withValues(alpha: 0.7),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.swap_horiz_rounded,
                            color: RoyalTheme.royalGold,
                            size: 16,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Swapping...',
                            style: TextStyle(
                              color: RoyalTheme.royalGold,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  widget.guessedPlayer.name,
                                  style: const TextStyle(
                                    color: RoyalTheme.creamText,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                ),
                                const Text(
                                  'Guessed',
                                  style: TextStyle(
                                    color: RoyalTheme.mutedLavender,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                  textAlign: TextAlign.end,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          RoyalCharacterPortrait(
                            role: targetAvatarRole,
                            avatarId: widget.guessedPlayer.avatarId,
                            size: 40,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),

            // Continuous Stage: Swapping -> Zooming -> 3D Flipping
            LayoutBuilder(
              builder: (context, constraints) {
                const cardAspect = 571.0 / 1024.0;
                final initialCardWidth =
                    constraints.maxWidth < 380 ? 94.0 : 106.0;
                final initialCardHeight = initialCardWidth / cardAspect;

                final heroCardWidth = math.min(
                  constraints.maxWidth * 0.62,
                  196.0,
                );
                final heroCardHeight = heroCardWidth / cardAspect;

                final separation = (constraints.maxWidth / 2) -
                    (initialCardWidth / 2) -
                    16.0;

                final stageHeight = heroCardHeight + 20;

                return SizedBox(
                  height: stageHeight,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Subdued orbit track (fades out as zoom occurs)
                      AnimatedBuilder(
                        animation: _zoomAnimation,
                        builder: (context, _) {
                          final opacity =
                              (1.0 - _zoomAnimation.value * 2.0).clamp(0.0, 1.0);
                          if (opacity <= 0) return const SizedBox.shrink();
                          return Opacity(
                            opacity: opacity,
                            child: Container(
                              height: 2,
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    RoyalTheme.royalGold
                                        .withValues(alpha: 0.35),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                      // Card A (Given away to opponent: moves left -> right, then dissolves)
                      AnimatedBuilder(
                        animation: Listenable.merge(
                            [_swapAnimation, _zoomAnimation]),
                        builder: (context, _) {
                          final swapT = _swapAnimation.value;
                          final zoomT = _zoomAnimation.value;
                          final opacity =
                              (1.0 - zoomT * 2.0).clamp(0.0, 1.0);

                          if (opacity <= 0) return const SizedBox.shrink();

                          final x = -separation + (2 * separation * swapT);
                          final arc = -28.0 * math.sin(swapT * math.pi);
                          final scale = 1.0 + 0.12 * math.sin(swapT * math.pi);
                          final tilt = -0.15 * math.sin(swapT * math.pi);

                          return Opacity(
                            opacity: opacity,
                            child: Transform.translate(
                              offset: Offset(x, arc),
                              child: Transform.rotate(
                                angle: tilt,
                                child: Transform.scale(
                                  scale: scale,
                                  child: _CardBackVisual(
                                    width: initialCardWidth,
                                    height: initialCardHeight,
                                    borderColor: RoyalTheme.brightGold,
                                    tagLabel: swapT < 0.5
                                        ? '${widget.searcher.name}\'s Card'
                                        : 'To ${widget.guessedPlayer.name}',
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),

                      // Card B (YOUR NEW CARD: moves right -> left, then ZOOMS to center & FLIPS!)
                      AnimatedBuilder(
                        animation: Listenable.merge([
                          _swapAnimation,
                          _zoomAnimation,
                          _flipAnimation,
                        ]),
                        builder: (context, _) {
                          final swapT = _swapAnimation.value;
                          final zoomT = _zoomAnimation.value;
                          final isZoomed = zoomT >= 0.98;

                          // 1. Swap positioning
                          final swapX =
                              separation - (2 * separation * swapT);
                          final swapArc = 28.0 * math.sin(swapT * math.pi);
                          final swapScale =
                              1.0 - 0.08 * math.sin(swapT * math.pi);
                          final swapTilt =
                              0.15 * math.sin(swapT * math.pi);

                          // 2. Zoom positioning (from left slot -separation to center 0)
                          final targetX =
                              swapX + ((-swapX) * zoomT);
                          final targetY = swapArc * (1.0 - zoomT);
                          final targetTilt = swapTilt * (1.0 - zoomT);

                          final currentWidth = initialCardWidth +
                              ((heroCardWidth - initialCardWidth) * zoomT);
                          final currentHeight = initialCardHeight +
                              ((heroCardHeight - initialCardHeight) * zoomT);

                          // 3. 3D Flip angle around Y-axis
                          final flipAngle = _flipAnimation.value * math.pi;
                          final showFront = flipAngle >= math.pi / 2;

                          return Transform.translate(
                            offset: Offset(targetX, targetY),
                            child: Transform.rotate(
                              angle: targetTilt,
                              child: Transform.scale(
                                scale: swapScale,
                                child: GestureDetector(
                                  onTap: (isZoomed && widget.allowFlipReveal)
                                      ? _toggleFlip
                                      : null,
                                  child: MouseRegion(
                                    cursor: (isZoomed && widget.allowFlipReveal)
                                        ? SystemMouseCursors.click
                                        : SystemMouseCursors.basic,
                                    child: Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.identity()
                                        ..setEntry(3, 2, 0.0012)
                                        ..rotateY(flipAngle),
                                      child: showFront
                                          ? Transform(
                                              alignment: Alignment.center,
                                              transform: Matrix4.rotationY(
                                                  math.pi),
                                              child: _CardFrontHero(
                                                width: currentWidth,
                                                height: currentHeight,
                                                role: widget.receivedRole,
                                                accentColor: accent,
                                              ),
                                            )
                                          : _CardBackHero(
                                              width: currentWidth,
                                              height: currentHeight,
                                              isZoomed: isZoomed,
                                              ownerName: widget.searcher.name,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),

            const SizedBox(height: 14),

            // Dynamic Footer / Action Area (NO REPLAY BUTTON)
            AnimatedBuilder(
              animation:
                  Listenable.merge([_zoomAnimation, _flipAnimation]),
              builder: (context, _) {
                final zoomT = _zoomAnimation.value;
                if (zoomT < 0.6) {
                  return const SizedBox.shrink();
                }

                // Zoom completed: show sealed AI message when bot cannot reveal
                if (!widget.allowFlipReveal) {
                  return const Text(
                    'Secret card stays sealed for AI privacy.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: RoyalTheme.mutedLavender,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }

                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      );
    }
  }

/// Small card back visual for swap animation.
class _CardBackVisual extends StatelessWidget {
  const _CardBackVisual({
    required this.width,
    required this.height,
    required this.borderColor,
    required this.tagLabel,
  });

  final double width;
  final double height;
  final Color borderColor;
  final String tagLabel;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 2.2),
            boxShadow: [
              BoxShadow(
                color: borderColor.withValues(alpha: 0.40),
                blurRadius: 14,
                spreadRadius: 1,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              AppAssets.cardBackArtwork,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                decoration: const BoxDecoration(
                  gradient: RoyalTheme.goldGradient,
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  color: RoyalTheme.deepPurple,
                  size: 32,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: borderColor.withValues(alpha: 0.75),
              width: 1.2,
            ),
          ),
          child: Text(
            tagLabel,
            style: TextStyle(
              color: borderColor,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Large Card Backface with glowing border and tap-to-flip indicator.
class _CardBackHero extends StatelessWidget {
  const _CardBackHero({
    required this.width,
    required this.height,
    required this.isZoomed,
    required this.ownerName,
  });

  final double width;
  final double height;
  final bool isZoomed;
  final String ownerName;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: RoyalTheme.brightGold,
          width: isZoomed ? 2.6 : 2.0,
        ),
        boxShadow: [
          BoxShadow(
            color: RoyalTheme.brightGold.withValues(alpha: isZoomed ? 0.45 : 0.25),
            blurRadius: isZoomed ? 20 : 12,
            spreadRadius: isZoomed ? 2 : 0,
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
                  gradient: RoyalTheme.goldGradient,
                ),
                child: const Center(
                  child: Icon(
                    Icons.security_rounded,
                    color: RoyalTheme.deepPurple,
                    size: 44,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Large Card Frontface displaying the actual role front image, badge, and points.
class _CardFrontHero extends StatelessWidget {
  const _CardFrontHero({
    required this.width,
    required this.height,
    required this.role,
    required this.accentColor,
  });

  final double width;
  final double height;
  final RoleType role;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accentColor, width: 2.8),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.50),
            blurRadius: 22,
            spreadRadius: 2,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: RoyalCardFaceArtwork(
          role: role,
          customPortrait:
              CustomCardScope.maybeOf(context)?.activePortraitForRole(role),
        ),
      ),
    );
  }
}

/// Face-down physical card swap animation shown to spectators (or bots)
/// when two other players swap chits, keeping both secret roles strictly hidden.
class RoyalFaceDownSwapView extends StatefulWidget {
  const RoyalFaceDownSwapView({
    super.key,
    required this.searcher,
    required this.guessedPlayer,
    required this.searcherRole,
    this.onSwapSound,
  });

  final Player searcher;
  final Player guessedPlayer;
  final RoleType searcherRole;
  final VoidCallback? onSwapSound;

  @override
  State<RoyalFaceDownSwapView> createState() => _RoyalFaceDownSwapViewState();
}

class _RoyalFaceDownSwapViewState extends State<RoyalFaceDownSwapView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _swapController;
  late final Animation<double> _swapAnimation;
  bool _swapSoundPlayed = false;

  @override
  void initState() {
    super.initState();
    _swapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _swapAnimation = CurvedAnimation(
      parent: _swapController,
      curve: Curves.easeInOutCubicEmphasized,
    );
    _swapController.addListener(() {
      if (_swapController.value >= 0.45 && !_swapSoundPlayed) {
        _swapSoundPlayed = true;
        widget.onSwapSound?.call();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _swapController.forward();
      }
    });
  }

  @override
  void dispose() {
    _swapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final searcherRoleDef = RoleCatalog.of(widget.searcherRole);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _swapController,
            builder: (context, _) {
              final done = _swapController.isCompleted;
              return Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        RoyalCharacterPortrait(
                          role: widget.searcher.avatarRole ?? widget.searcherRole,
                          avatarId: widget.searcher.avatarId,
                          size: 40,
                          isHighlighted: true,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.searcher.name,
                                style: const TextStyle(
                                  color: RoyalTheme.creamText,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                searcherRoleDef.displayName,
                                style: const TextStyle(
                                  color: RoyalTheme.royalGold,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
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
                      color: Colors.black.withValues(alpha: 0.50),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: RoyalTheme.royalGold.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          done ? Icons.check_circle_outline_rounded : Icons.swap_horiz_rounded,
                          color: done ? RoyalTheme.emeraldSuccess : RoyalTheme.royalGold,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          done ? 'Swapped!' : 'Swapping...',
                          style: TextStyle(
                            color: done ? RoyalTheme.emeraldSuccess : RoyalTheme.royalGold,
                            fontWeight: FontWeight.w800,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                widget.guessedPlayer.name,
                                style: const TextStyle(
                                  color: RoyalTheme.creamText,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                              ),
                              const Text(
                                'Guessed',
                                style: TextStyle(
                                  color: RoyalTheme.mutedLavender,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11.5,
                                ),
                                textAlign: TextAlign.end,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        RoyalCharacterPortrait(
                          avatarId: widget.guessedPlayer.avatarId,
                          size: 40,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              const cardAspect = 571.0 / 1024.0;
              final cardWidth = constraints.maxWidth < 380 ? 94.0 : 106.0;
              final cardHeight = cardWidth / cardAspect;
              final separation =
                  (constraints.maxWidth / 2) - (cardWidth / 2) - 16.0;
              final stageHeight = cardHeight + 68.0;

              return SizedBox(
                height: stageHeight,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 2,
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            RoyalTheme.royalGold.withValues(alpha: 0.35),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _swapAnimation,
                      builder: (context, _) {
                        final t = _swapAnimation.value;
                        final x = -separation + (2 * separation * t);
                        final arc = -28.0 * math.sin(t * math.pi);
                        final scale = 1.0 + 0.12 * math.sin(t * math.pi);
                        final tilt = -0.15 * math.sin(t * math.pi);

                        return Transform.translate(
                          offset: Offset(x, arc),
                          child: Transform.rotate(
                            angle: tilt,
                            child: Transform.scale(
                              scale: scale,
                              child: _CardBackVisual(
                                width: cardWidth,
                                height: cardHeight,
                                borderColor: RoyalTheme.brightGold,
                                tagLabel: t < 0.5
                                    ? '${widget.searcher.name}\'s Chit'
                                    : 'To ${widget.guessedPlayer.name}',
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    AnimatedBuilder(
                      animation: _swapAnimation,
                      builder: (context, _) {
                        final t = _swapAnimation.value;
                        final x = separation - (2 * separation * t);
                        final arc = 28.0 * math.sin(t * math.pi);
                        final scale = 1.0 - 0.08 * math.sin(t * math.pi);
                        final tilt = 0.15 * math.sin(t * math.pi);

                        return Transform.translate(
                          offset: Offset(x, arc),
                          child: Transform.rotate(
                            angle: tilt,
                            child: Transform.scale(
                              scale: scale,
                              child: _CardBackVisual(
                                width: cardWidth,
                                height: cardHeight,
                                borderColor: RoyalTheme.mutedLavender,
                                tagLabel: t < 0.5
                                    ? '${widget.guessedPlayer.name}\'s Chit'
                                    : 'To ${widget.searcher.name}',
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
