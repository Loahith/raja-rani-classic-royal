import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// Bounded golden confetti celebration particle burst that settles cleanly.
class RoyalConfettiBurst extends StatefulWidget {
  const RoyalConfettiBurst({
    super.key,
    this.active = true,
  });

  final bool active;

  @override
  State<RoyalConfettiBurst> createState() => _RoyalConfettiBurstState();
}

class _RoyalConfettiBurstState extends State<RoyalConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    if (widget.active) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant RoyalConfettiBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isCompleted) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            painter: _ConfettiPainter(progress: _controller.value),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.progress});

  final double progress;

  static const List<Color> _palette = [
    RoyalTheme.royalGold,
    RoyalTheme.emeraldRoyal,
    RoyalTheme.turquoiseAccent,
    RoyalTheme.rubyRed,
    RoyalTheme.creamText,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final fade = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final paint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < 28; i++) {
      final seed = i * 37.0;
      final startX = ((i * 19 + 7) % 100) / 100 * size.width;
      final driftX = math.sin(progress * 6 + seed) * 24;
      final y = (-20 + progress * (size.height * 0.85)) + (i % 5) * 18;
      final angle = progress * 8 + seed;
      final color = _palette[i % _palette.length].withValues(alpha: fade * 0.9);

      paint.color = color;
      canvas.save();
      canvas.translate(startX + driftX, y);
      canvas.rotate(angle);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -3, 8, 6),
          const Radius.circular(1.5),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Animated numeric score counter counting smoothly up to [targetValue].
class AnimatedScoreCounter extends StatelessWidget {
  const AnimatedScoreCounter({
    super.key,
    required this.targetValue,
    this.prefix = '',
    this.suffix = ' pts',
    this.style,
  });

  final int targetValue;
  final String prefix;
  final String suffix;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: targetValue),
      duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return Text('$prefix$value$suffix', style: style);
      },
    );
  }
}

/// Winning crown widget with celebratory entrance scale & shimmer rotation.
class AnimatedWinningCrown extends StatelessWidget {
  const AnimatedWinningCrown({super.key, this.size = 52});

  final double size;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.65, end: 1.0),
      duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder: (context, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RoyalTheme.goldGradient,
          boxShadow: [
            BoxShadow(
              color: RoyalTheme.royalGold.withValues(alpha: 0.45),
              blurRadius: 20,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Icon(
          Icons.workspace_premium_rounded,
          color: RoyalTheme.deepPurple,
          size: size,
        ),
      ),
    );
  }
}
