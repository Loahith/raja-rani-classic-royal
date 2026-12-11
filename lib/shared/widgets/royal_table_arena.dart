import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/role.dart';
import 'role_badge.dart';
import 'royal_character_portrait.dart';
import 'royal_chit_card.dart';

/// Immutable view-model for a single seat around [RoyalTableArena].
class RoyalTableSeat {
  const RoyalTableSeat({
    required this.id,
    required this.displayName,
    required this.seatIndex,
    this.avatarId,
    this.avatarRole,
    this.score,
    this.isBot = false,
    this.isConnected = true,
    this.isCurrentSearcher = false,
    this.isLocalPlayer = false,
    this.isEligibleTarget = false,
    this.confirmedRole,
    this.localSecretRole,
  });

  final String id;
  final String displayName;
  final int seatIndex;
  final String? avatarId;
  final RoleType? avatarRole;
  final int? score;
  final bool isBot;
  final bool isConnected;
  final bool isCurrentSearcher;
  final bool isLocalPlayer;
  final bool isEligibleTarget;
  final RoleType? confirmedRole;
  final RoleType? localSecretRole;
}

/// Configuration for animating a card swap directly across [RoyalTableArena].
class RoyalTableSwapSpec {
  const RoyalTableSwapSpec({
    required this.searcherPlayerId,
    required this.guessedPlayerId,
    this.revealedNewRole,
    this.viewerPlayerId,
    this.allowFlipReveal = false,
    this.revealRequested = false,
    this.sealedMessage,
    this.onReadyToReveal,
    this.onCardRevealed,
    this.onSwapSound,
    this.onFlipSound,
    this.cardPortraitResolver,
    this.overlayKey,
  });

  final String searcherPlayerId;
  final String guessedPlayerId;
  final RoleType? revealedNewRole;
  final String? viewerPlayerId;
  final bool allowFlipReveal;
  final bool revealRequested;
  final String? sealedMessage;
  final VoidCallback? onReadyToReveal;
  final VoidCallback? onCardRevealed;
  final VoidCallback? onSwapSound;
  final VoidCallback? onFlipSound;
  final ImageProvider? Function(RoleType role)? cardPortraitResolver;
  final Key? overlayKey;
}

/// Center royal oval table with stacked royal chits in the middle and
/// 4–8 player seats arranged around the perimeter rail.
class RoyalTableArena extends StatelessWidget {
  const RoyalTableArena({
    super.key,
    required this.seats,
    required this.targetRole,
    this.roundNumber = 1,
    this.selectedSeatId,
    this.canSelect = true,
    this.onSelectSeat,
    this.seatKeyBuilder,
    this.hideLocalSecretRole = false,
    this.swapSpec,
  });

  final List<RoyalTableSeat> seats;
  final RoleType targetRole;
  final int roundNumber;
  final String? selectedSeatId;
  final bool canSelect;
  final ValueChanged<RoyalTableSeat>? onSelectSeat;
  final Key Function(RoyalTableSeat seat)? seatKeyBuilder;
  final bool hideLocalSecretRole;
  final RoyalTableSwapSpec? swapSpec;

  /// Orders seats clockwise starting from the anchored bottom seat
  /// (local player when present, otherwise seat 0 — never rotates on turn changes).
  List<RoyalTableSeat> _orderedSeats() {
    if (seats.isEmpty) return const [];
    final sorted = [...seats]
      ..sort((a, b) => a.seatIndex.compareTo(b.seatIndex));

    final anchorIdx = sorted.indexWhere((s) => s.isLocalPlayer);
    if (anchorIdx <= 0) return sorted;

    return [
      ...sorted.sublist(anchorIdx),
      ...sorted.sublist(0, anchorIdx),
    ];
  }

  /// Normalized `(x, y)` coordinates in `[-1.0, 1.0]` clockwise from bottom-center.
  static List<Offset> _perimeterOffsets(int count) {
    switch (count) {
      case 1:
      case 2:
      case 3:
      case 4:
        return const [
          Offset(0.0, 1.0),
          Offset(-1.0, 0.0),
          Offset(0.0, -1.0),
          Offset(1.0, 0.0),
        ];
      case 5:
        return const [
          Offset(0.0, 1.0),
          Offset(-1.0, 0.34),
          Offset(-0.68, -0.84),
          Offset(0.68, -0.84),
          Offset(1.0, 0.34),
        ];
      case 6:
        return const [
          Offset(0.0, 1.0),
          Offset(-1.0, 0.40),
          Offset(-1.0, -0.44),
          Offset(0.0, -1.0),
          Offset(1.0, -0.44),
          Offset(1.0, 0.40),
        ];
      case 7:
        return const [
          Offset(0.0, 1.0),
          Offset(-1.0, 0.48),
          Offset(-1.0, -0.10),
          Offset(-0.66, -0.88),
          Offset(0.66, -0.88),
          Offset(1.0, -0.10),
          Offset(1.0, 0.48),
        ];
      default:
        return const [
          Offset(0.0, 1.0),
          Offset(-1.0, 0.50),
          Offset(-1.0, 0.0),
          Offset(-0.96, -0.52),
          Offset(0.0, -1.0),
          Offset(0.96, -0.52),
          Offset(1.0, 0.0),
          Offset(1.0, 0.50),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordered = _orderedSeats();
    final offsets = _perimeterOffsets(ordered.length);
    final hasActiveTurn = ordered.any((s) => s.isCurrentSearcher);

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 440.0;
        final h = constraints.maxHeight.isFinite ? constraints.maxHeight : 420.0;

        final compact = h < 340 || w < 360;
        final podWidth = math.min(
          w * (compact ? 0.30 : 0.31),
          compact ? 114.0 : 138.0,
        );
        final showPeekCard = !compact && h >= 400;
        final podHeight = showPeekCard ? 70.0 : (compact ? 44.0 : 52.0);

        final halfSpanX = math.max(0.0, (w - podWidth) / 2.0 - 4.0);
        final halfSpanY = math.max(0.0, (h - podHeight) / 2.0 - 4.0);
        final cx = w / 2.0;
        final cy = h / 2.0;

        final tableInsetX = math.min(w * 0.16, podWidth * 0.46);
        final tableInsetY = math.min(h * 0.14, podHeight * 0.52);
        final tableRect = Rect.fromLTRB(
          tableInsetX,
          tableInsetY,
          math.max(tableInsetX + 40, w - tableInsetX),
          math.max(tableInsetY + 40, h - tableInsetY),
        );

        final seatCenters = <String, Offset>{};
        for (var i = 0; i < ordered.length; i++) {
          final pos = offsets[i % offsets.length];
          seatCenters[ordered[i].id] = Offset(
            cx + (pos.dx * halfSpanX),
            cy + (pos.dy * halfSpanY),
          );
        }

        return SizedBox(
          key: const ValueKey('royal_table_arena'),
          width: w,
          height: h,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // 1. Center Oval Royal Table
              Positioned.fromRect(
                rect: tableRect,
                child: CustomPaint(
                  painter: _RoyalTablePainter(),
                  child: swapSpec != null
                      ? const SizedBox.shrink()
                      : Center(
                          child: _TableCenterHub(
                            targetRole: targetRole,
                            roundNumber: roundNumber,
                            compact: compact,
                          ),
                        ),
                ),
              ),

              // 2. Perimeter Player Seats
              for (var i = 0; i < ordered.length; i++)
                Builder(
                  builder: (context) {
                    final seat = ordered[i];
                    final center = seatCenters[seat.id]!;
                    final left = center.dx - (podWidth / 2);
                    final top = center.dy - (podHeight / 2);
                    final isSwapParticipant = swapSpec != null &&
                        (seat.id == swapSpec!.searcherPlayerId ||
                            seat.id == swapSpec!.guessedPlayerId);

                    return Positioned(
                      left: left,
                      top: top,
                      width: podWidth,
                      height: podHeight,
                      child: _RoyalTableSeatPod(
                        seatKey: seat.isEligibleTarget
                            ? seatKeyBuilder?.call(seat)
                            : null,
                        seat: seat,
                        compact: compact,
                        showPeekCard: showPeekCard,
                        hideLocalSecretRole: hideLocalSecretRole,
                        hasActiveTurn: hasActiveTurn,
                        isSelected:
                            selectedSeatId == seat.id || isSwapParticipant,
                        onTap: (canSelect &&
                                seat.isEligibleTarget &&
                                onSelectSeat != null)
                            ? () => onSelectSeat!(seat)
                            : null,
                      ),
                    );
                  },
                ),

              // 3. In-Table Card Swap & Reveal Overlay
              if (swapSpec != null)
                Positioned.fill(
                  child: _InTableSwapOverlay(
                    key: swapSpec!.overlayKey,
                    spec: swapSpec!,
                    arenaSize: Size(w, h),
                    seatCenters: seatCenters,
                    compact: compact,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RoyalTablePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final outerRect = Offset.zero & size;
    final outerRRect = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(math.min(size.width, size.height) * 0.46),
    );

    // Soft outer drop shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.60)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.drawRRect(outerRRect.shift(const Offset(0, 6)), shadowPaint);

    // Carved mahogany/royal bronze rail
    final railPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF4A251B),
          Color(0xFF28110C),
          Color(0xFF3E1C14),
        ],
      ).createShader(outerRect);
    canvas.drawRRect(outerRRect, railPaint);

    // Gold outer edge highlight
    final railRimPaint = Paint()
      ..color = RoyalTheme.royalGold.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    canvas.drawRRect(outerRRect.deflate(1.2), railRimPaint);

    // Velvet felt interior
    final railThickness = math.min(size.width, size.height) * 0.055;
    final feltRect = outerRect.deflate(railThickness.clamp(8.0, 18.0));
    final feltRRect = RRect.fromRectAndRadius(
      feltRect,
      Radius.circular(math.min(feltRect.width, feltRect.height) * 0.45),
    );

    final feltPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment.center,
        radius: 0.85,
        colors: [
          Color(0xFF4E208E),
          Color(0xFF2F115A),
          Color(0xFF1C0838),
        ],
        stops: [0.0, 0.62, 1.0],
      ).createShader(feltRect);
    canvas.drawRRect(feltRRect, feltPaint);

    // Inner gold filigree oval line
    final innerTrimRect = feltRect.deflate(math.min(18.0, feltRect.width * 0.08));
    if (innerTrimRect.width > 30 && innerTrimRect.height > 30) {
      final innerTrimRRect = RRect.fromRectAndRadius(
        innerTrimRect,
        Radius.circular(
          math.min(innerTrimRect.width, innerTrimRect.height) * 0.44,
        ),
      );
      final innerTrimPaint = Paint()
        ..color = RoyalTheme.royalGold.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      canvas.drawRRect(innerTrimRRect, innerTrimPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TableCenterHub extends StatelessWidget {
  const _TableCenterHub({
    required this.targetRole,
    required this.roundNumber,
    required this.compact,
  });

  final RoleType targetRole;
  final int roundNumber;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cardW = compact ? 24.0 : 30.0;
    final cardH = compact ? 34.0 : 44.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Fanned stack of royal chit backs in center of table
        SizedBox(
          width: cardW + 28,
          height: cardH + 6,
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < 4; i++)
                Transform.translate(
                  offset: Offset((i - 1.5) * 6.0, (i % 2 == 0 ? 1.0 : -1.0)),
                  child: Transform.rotate(
                    angle: (i - 1.5) * 0.06,
                    child: Container(
                      width: cardW,
                      height: cardH,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: RoyalTheme.brightGold.withValues(alpha: 0.78),
                          width: 1.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.45),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.asset(
                          AppAssets.cardBackArtwork,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            decoration: const BoxDecoration(
                              gradient: RoyalTheme.royalCardGradient,
                            ),
                            child: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 12,
                              color: RoyalTheme.royalGold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: compact ? 4 : 6),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8 : 11,
            vertical: compact ? 3 : 5,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: RoyalTheme.royalGold.withValues(alpha: 0.60),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'R$roundNumber • Find ',
                style: TextStyle(
                  color: RoyalTheme.creamText,
                  fontSize: compact ? 9.5 : 11.0,
                  fontWeight: FontWeight.w700,
                ),
              ),
              RoleBadge(role: targetRole, compact: true),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoyalTableSeatPod extends StatelessWidget {
  const _RoyalTableSeatPod({
    this.seatKey,
    required this.seat,
    required this.compact,
    required this.showPeekCard,
    required this.hideLocalSecretRole,
    required this.hasActiveTurn,
    required this.isSelected,
    this.onTap,
  });

  final Key? seatKey;
  final RoyalTableSeat seat;
  final bool compact;
  final bool showPeekCard;
  final bool hideLocalSecretRole;
  final bool hasActiveTurn;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isConfirmed = seat.confirmedRole != null;
    final accentBorder = isSelected
        ? RoyalTheme.brightGold
        : seat.isCurrentSearcher
            ? RoyalTheme.emeraldSuccess
            : isConfirmed
                ? RoyalTheme.emeraldSuccess.withValues(alpha: 0.72)
                : seat.isEligibleTarget
                    ? RoyalTheme.royalGold.withValues(alpha: 0.48)
                    : Colors.white24;

    final String statusText;
    final Color statusColor;
    if (!seat.isConnected) {
      statusText = 'Offline';
      statusColor = RoyalTheme.amberGold;
    } else if (isConfirmed) {
      statusText = '${RoleCatalog.of(seat.confirmedRole!).displayName} ✓';
      statusColor = RoyalTheme.emeraldSuccess;
    } else if (seat.isCurrentSearcher) {
      statusText = 'Searching';
      statusColor = RoyalTheme.brightGold;
    } else if (isSelected) {
      statusText = 'Selected';
      statusColor = RoyalTheme.deepPurple;
    } else if (seat.score != null) {
      statusText = '${seat.score} pts';
      statusColor = RoyalTheme.royalGold;
    } else if (seat.isBot) {
      statusText = 'AI Bot';
      statusColor = RoyalTheme.mutedLavender;
    } else {
      statusText = 'Seat ${seat.seatIndex + 1}';
      statusColor = RoyalTheme.mutedLavender;
    }

    final avatarSize = compact ? 26.0 : 32.0;

    final pillBody = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        gradient: isSelected
            ? RoyalTheme.goldGradient
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xEE2B1252),
                  Color(0xEE180831),
                ],
              ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentBorder,
          width: seat.isCurrentSearcher
              ? 2.4
              : isSelected
                  ? 2.0
                  : 1.1,
        ),
        boxShadow: [
          if (seat.isCurrentSearcher)
            BoxShadow(
              color: RoyalTheme.emeraldSuccess.withValues(alpha: 0.45),
              blurRadius: 12,
              spreadRadius: 1,
            )
          else if (isSelected)
            BoxShadow(
              color: accentBorder.withValues(alpha: 0.42),
              blurRadius: 10,
              spreadRadius: 1,
            )
          else
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 6,
            ),
        ],
      ),
      child: Row(
        children: [
          RoyalCharacterPortrait(
            role: seat.avatarRole ??
                seat.confirmedRole ??
                RoleType.values[seat.seatIndex % RoleType.values.length],
            avatarId: seat.avatarId,
            size: avatarSize,
            isHighlighted: isSelected,
            isTurnActive: seat.isCurrentSearcher,
            isDimmed: hasActiveTurn && !seat.isCurrentSearcher && !isSelected,
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        seat.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected
                              ? RoyalTheme.deepPurple
                              : RoyalTheme.creamText,
                          fontSize: compact ? 10.0 : 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (seat.isBot) ...[
                      const SizedBox(width: 2),
                      Icon(
                        Icons.smart_toy_rounded,
                        size: compact ? 9 : 11,
                        color: isSelected
                            ? RoyalTheme.deepPurple
                            : RoyalTheme.brightGold,
                      ),
                    ],
                  ],
                ),
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: compact ? 8.5 : 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final interactivePill = Material(
      color: Colors.transparent,
      child: InkWell(
        key: seatKey,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: pillBody,
      ),
    );

    if (!showPeekCard) {
      return Center(child: interactivePill);
    }

    // Optional mini peeking chit above the player badge (matches reference table composition)
    final showLocalCardFace = seat.isLocalPlayer &&
        seat.localSecretRole != null &&
        !hideLocalSecretRole;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isConfirmed)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: RoyalTheme.emeraldSuccess.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: RoyalTheme.emeraldSuccess),
            ),
            child: Text(
              RoleCatalog.of(seat.confirmedRole!).displayName,
              style: const TextStyle(
                color: RoyalTheme.creamText,
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          )
        else if (showLocalCardFace)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: RoyalTheme.royalGold.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: RoyalTheme.brightGold),
            ),
            child: Text(
              RoleCatalog.of(seat.localSecretRole!).displayName,
              style: const TextStyle(
                color: RoyalTheme.brightGold,
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          )
        else
          Container(
            width: 24,
            height: 15,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: RoyalTheme.royalGold.withValues(alpha: 0.55),
                width: 0.9,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Image.asset(
                AppAssets.cardBackArtwork,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: RoyalTheme.plumSurface,
                ),
              ),
            ),
          ),
        const SizedBox(height: 2),
        interactivePill,
      ],
    );
  }
}

class _InTableSwapOverlay extends StatefulWidget {
  const _InTableSwapOverlay({
    super.key,
    required this.spec,
    required this.arenaSize,
    required this.seatCenters,
    required this.compact,
  });

  final RoyalTableSwapSpec spec;
  final Size arenaSize;
  final Map<String, Offset> seatCenters;
  final bool compact;

  @override
  State<_InTableSwapOverlay> createState() => _InTableSwapOverlayState();
}

class _InTableSwapOverlayState extends State<_InTableSwapOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _swapController;
  late final Animation<double> _swapAnim;
  late final AnimationController _zoomController;
  late final Animation<double> _zoomAnim;
  late final AnimationController _flipController;
  late final Animation<double> _flipAnim;

  Timer? _zoomDelayTimer;
  bool _swapSoundPlayed = false;
  bool _readyNotified = false;
  bool _isFlipped = false;

  @override
  void initState() {
    super.initState();

    _swapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _swapAnim = CurvedAnimation(
      parent: _swapController,
      curve: Curves.easeInOutCubicEmphasized,
    );
    _swapController.addListener(() {
      if (_swapController.value >= 0.45 && !_swapSoundPlayed) {
        _swapSoundPlayed = true;
        widget.spec.onSwapSound?.call();
      }
    });

    _zoomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _zoomAnim = CurvedAnimation(
      parent: _zoomController,
      curve: Curves.easeOutBack,
    );

    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _flipAnim = CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOutCubic,
    );

    _swapController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        final shouldZoom = widget.spec.allowFlipReveal &&
            widget.spec.revealedNewRole != null;
        if (shouldZoom) {
          _zoomDelayTimer?.cancel();
          _zoomDelayTimer = Timer(const Duration(milliseconds: 150), () {
            if (mounted) _zoomController.forward();
          });
        } else if (!_readyNotified) {
          _readyNotified = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.spec.onReadyToReveal?.call();
          });
        }
      }
    });

    _zoomController.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_readyNotified) {
        _readyNotified = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.spec.onReadyToReveal?.call();
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _swapController.value = 1.0;
        final shouldZoom = widget.spec.allowFlipReveal &&
            widget.spec.revealedNewRole != null;
        if (shouldZoom) {
          _zoomController.value = 1.0;
        }
        if (!_readyNotified) {
          _readyNotified = true;
          widget.spec.onReadyToReveal?.call();
        }
      } else {
        _swapController.forward();
      }
    });
  }

  @override
  void didUpdateWidget(covariant _InTableSwapOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spec.revealRequested &&
        !oldWidget.spec.revealRequested &&
        widget.spec.allowFlipReveal &&
        !_isFlipped) {
      _isFlipped = true;
      _flipController.forward();
      widget.spec.onFlipSound?.call();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.spec.onCardRevealed?.call();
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
    widget.spec.onFlipSound?.call();
    setState(() {
      _isFlipped = !_isFlipped;
      if (_isFlipped) {
        _flipController.forward();
        widget.spec.onCardRevealed?.call();
      } else {
        _flipController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.arenaSize.width;
    final h = widget.arenaSize.height;
    final tableCenter = Offset(w / 2, h / 2);

    final fromCenter = widget.seatCenters[widget.spec.searcherPlayerId] ??
        Offset(w * 0.25, h * 0.5);
    final toCenter = widget.seatCenters[widget.spec.guessedPlayerId] ??
        Offset(w * 0.75, h * 0.5);

    final dx = toCenter.dx - fromCenter.dx;
    final dy = toCenter.dy - fromCenter.dy;
    final dist = math.max(1.0, math.sqrt(dx * dx + dy * dy));
    final normal = Offset(-dy / dist, dx / dist);
    final arcDepth = math.min(46.0, dist * 0.22);

    final miniW = widget.compact ? 32.0 : 40.0;
    final miniH = miniW / (571.0 / 1024.0);
    final heroH = math.max(110.0, math.min(h * 0.62, 210.0));
    final heroW = heroH * (571.0 / 1024.0);

    final receiverIsGuessed =
        widget.spec.viewerPlayerId == widget.spec.guessedPlayerId;
    final canZoom = widget.spec.allowFlipReveal &&
        widget.spec.revealedNewRole != null;

    return AnimatedBuilder(
      animation: Listenable.merge([_swapAnim, _zoomAnim, _flipAnim]),
      builder: (context, _) {
        final swapT = _swapAnim.value;
        final zoomT = canZoom ? _zoomAnim.value : 0.0;
        final isZoomed = canZoom && zoomT >= 0.96;
        final swapDone = _swapController.isCompleted;

        final posA = Offset.lerp(fromCenter, toCenter, swapT)! +
            normal * (arcDepth * math.sin(swapT * math.pi));
        final posB = Offset.lerp(toCenter, fromCenter, swapT)! -
            normal * (arcDepth * math.sin(swapT * math.pi));

        final scaleA = 1.0 + 0.16 * math.sin(swapT * math.pi);
        final scaleB = 1.0 + 0.16 * math.sin(swapT * math.pi);
        final tiltA = -0.14 * math.sin(swapT * math.pi);
        final tiltB = 0.14 * math.sin(swapT * math.pi);

        final nonViewerOpacity = (1.0 - zoomT * 2.2).clamp(0.0, 1.0);
        final viewerStart = receiverIsGuessed ? posA : posB;
        final viewerPos = Offset.lerp(viewerStart, tableCenter, zoomT)!;
        final viewerW = miniW + (heroW - miniW) * zoomT;
        final viewerH = miniH + (heroH - miniH) * zoomT;
        final viewerTilt =
            (receiverIsGuessed ? tiltA : tiltB) * (1.0 - zoomT);

        final flipAngle = _flipAnim.value * math.pi;
        final showFront = flipAngle >= math.pi / 2;

        return Stack(
          alignment: Alignment.center,
          children: [
            // Soft scrim behind zoomed card while seats stay visible around table
            if (zoomT > 0.01)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.48 * zoomT),
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),

            // Center Status Pill when swap is running or sealed
            if (zoomT < 0.25)
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: swapDone && !canZoom
                              ? RoyalTheme.emeraldSuccess
                              : RoyalTheme.royalGold,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            swapDone && !canZoom
                                ? Icons.check_circle_outline_rounded
                                : Icons.swap_horiz_rounded,
                            size: 15,
                            color: swapDone && !canZoom
                                ? RoyalTheme.emeraldSuccess
                                : RoyalTheme.brightGold,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            swapDone && !canZoom ? 'Swapped!' : 'Swapping...',
                            style: TextStyle(
                              color: swapDone && !canZoom
                                  ? RoyalTheme.emeraldSuccess
                                  : RoyalTheme.brightGold,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (swapDone &&
                        !canZoom &&
                        widget.spec.sealedMessage != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 28),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.74),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: RoyalTheme.royalGold.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          widget.spec.sealedMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RoyalTheme.creamText,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // Non-zooming card (Card A when searcher views; Card B when guessed views; both when sealed)
            if (!canZoom || nonViewerOpacity > 0)
              Positioned(
                left: (receiverIsGuessed ? posB.dx : posA.dx) -
                    (miniW * (receiverIsGuessed ? scaleB : scaleA)) / 2,
                top: (receiverIsGuessed ? posB.dy : posA.dy) -
                    (miniH * (receiverIsGuessed ? scaleB : scaleA)) / 2,
                child: Opacity(
                  opacity: canZoom ? nonViewerOpacity : 1.0,
                  child: Transform.rotate(
                    angle: receiverIsGuessed ? tiltB : tiltA,
                    child: _InTableCardBack(
                      width: miniW * (receiverIsGuessed ? scaleB : scaleA),
                      height: miniH * (receiverIsGuessed ? scaleB : scaleA),
                    ),
                  ),
                ),
              ),

            // Second card: either flies sealed across table OR zooms to center & flips in 3D
            Positioned(
              left: viewerPos.dx - viewerW / 2,
              top: viewerPos.dy - viewerH / 2,
              child: GestureDetector(
                onTap: (isZoomed && widget.spec.allowFlipReveal)
                    ? _toggleFlip
                    : null,
                child: MouseRegion(
                  cursor: (isZoomed && widget.spec.allowFlipReveal)
                      ? SystemMouseCursors.click
                      : SystemMouseCursors.basic,
                  child: Transform.rotate(
                    angle: viewerTilt,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(flipAngle),
                      child: showFront && widget.spec.revealedNewRole != null
                          ? Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.rotationY(math.pi),
                              child: _InTableCardFront(
                                width: viewerW,
                                height: viewerH,
                                role: widget.spec.revealedNewRole!,
                                customPortrait:
                                    widget.spec.cardPortraitResolver
                                            ?.call(widget.spec.revealedNewRole!) ??
                                        CustomCardScope.maybeOf(context)
                                            ?.activePortraitForRole(
                                          widget.spec.revealedNewRole!,
                                        ),
                              ),
                            )
                          : _InTableCardBack(
                              width: viewerW,
                              height: viewerH,
                              highlightGlow: isZoomed,
                            ),
                    ),
                  ),
                ),
              ),
            ),

            if (isZoomed && !_isFlipped)
              Positioned(
                bottom: math.max(8.0, (h - heroH) / 2 - 28.0),
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: RoyalTheme.brightGold),
                    ),
                    child: const Text(
                      'TAP CARD TO REVEAL',
                      style: TextStyle(
                        color: RoyalTheme.brightGold,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _InTableCardBack extends StatelessWidget {
  const _InTableCardBack({
    required this.width,
    required this.height,
    this.highlightGlow = false,
  });

  final double width;
  final double height;
  final bool highlightGlow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(highlightGlow ? 14 : 7),
        border: Border.all(
          color: RoyalTheme.brightGold,
          width: highlightGlow ? 2.2 : 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: highlightGlow
                ? RoyalTheme.brightGold.withValues(alpha: 0.45)
                : Colors.black.withValues(alpha: 0.55),
            blurRadius: highlightGlow ? 18 : 8,
            spreadRadius: highlightGlow ? 2 : 0,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(highlightGlow ? 12 : 6),
        child: Image.asset(
          AppAssets.cardBackArtwork,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            decoration: const BoxDecoration(
              gradient: RoyalTheme.royalCardGradient,
            ),
            child: const Center(
              child: Icon(
                Icons.auto_awesome_rounded,
                color: RoyalTheme.brightGold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InTableCardFront extends StatelessWidget {
  const _InTableCardFront({
    required this.width,
    required this.height,
    required this.role,
    this.customPortrait,
  });

  final double width;
  final double height;
  final RoleType role;
  final ImageProvider? customPortrait;

  @override
  Widget build(BuildContext context) {
    final accent = RoleVisuals.colorFor(role);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent, width: 2.4),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.45),
            blurRadius: 18,
            spreadRadius: 2,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: RoyalCardFaceArtwork(
          role: role,
          customPortrait: customPortrait,
        ),
      ),
    );
  }
}
