import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';

/// Renders a layered Indian royal palace scene with image asset support and
/// custom vector palace architecture fallback so screens stay crisp and readable.
class PalaceBackdrop extends StatelessWidget {
  const PalaceBackdrop({
    super.key,
    required this.scene,
    this.scrimOpacity = 0.40,
  });

  final PalaceScene scene;
  final double scrimOpacity;

  @override
  Widget build(BuildContext context) {
    final assetPath = AppAssets.backgroundForScene(scene);

    return Stack(
      fit: StackFit.expand,
      children: [
        _VectorPalaceScene(scene: scene),
        Image.asset(
          assetPath,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: scrimOpacity + 0.08),
                Colors.black.withValues(alpha: scrimOpacity * 0.40),
                Colors.black.withValues(alpha: scrimOpacity + 0.12),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VectorPalaceScene extends StatelessWidget {
  const _VectorPalaceScene({required this.scene});

  final PalaceScene scene;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _PalacePainter(scene: scene),
      child: const SizedBox.expand(),
    );
  }
}

class _PalacePainter extends CustomPainter {
  const _PalacePainter({required this.scene});

  final PalaceScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final topColor = _topColor();
    final midColor = _midColor();
    final bottomColor = _bottomColor();

    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, midColor, bottomColor],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // Starlight for night palace or celebration rays for victory stage
    if (scene == PalaceScene.nightPalace) {
      final starPaint = Paint()..color = RoyalTheme.creamText.withValues(alpha: 0.45);
      for (var i = 0; i < 18; i++) {
        final sx = ((i * 73) % 100) / 100 * size.width;
        final sy = ((i * 41) % 45) / 100 * size.height;
        canvas.drawCircle(Offset(sx, sy), (i % 3) + 1.0, starPaint);
      }
      final moonPaint = Paint()..color = RoyalTheme.brightGold.withValues(alpha: 0.65);
      canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.13), 24, moonPaint);
    } else if (scene == PalaceScene.victoryStage ||
        scene == PalaceScene.royalCourtReveal) {
      final rayPaint = Paint()
        ..color = RoyalTheme.royalGold.withValues(alpha: 0.08)
        ..style = PaintingStyle.fill;
      final centerTop = Offset(size.width * 0.5, 0);
      for (var i = -2; i <= 2; i++) {
        final ray = Path()
          ..moveTo(centerTop.dx, 0)
          ..lineTo(size.width * (0.5 + i * 0.22 - 0.06), size.height)
          ..lineTo(size.width * (0.5 + i * 0.22 + 0.06), size.height)
          ..close();
        canvas.drawPath(ray, rayPaint);
      }
    }

    // Cusped Indian palace arch silhouette
    final archPaint = Paint()
      ..color = RoyalTheme.royalGold.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final archPath = Path()
      ..moveTo(size.width * 0.08, size.height * 0.92)
      ..lineTo(size.width * 0.08, size.height * 0.28)
      ..quadraticBezierTo(
        size.width * 0.20,
        size.height * 0.14,
        size.width * 0.50,
        size.height * 0.08,
      )
      ..quadraticBezierTo(
        size.width * 0.80,
        size.height * 0.14,
        size.width * 0.92,
        size.height * 0.28,
      )
      ..lineTo(size.width * 0.92, size.height * 0.92);
    canvas.drawPath(archPath, archPaint);

    // Side pillars
    final pillarPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * 0.065, size.height),
      pillarPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.935, 0, size.width * 0.065, size.height),
      pillarPaint,
    );

    // Hanging warm palace lanterns
    _drawLantern(canvas, Offset(size.width * 0.16, size.height * 0.14));
    _drawLantern(canvas, Offset(size.width * 0.84, size.height * 0.14));
  }

  void _drawLantern(Canvas canvas, Offset center) {
    final cordPaint = Paint()
      ..color = RoyalTheme.royalGold.withValues(alpha: 0.45)
      ..strokeWidth = 1.5;
    canvas.drawLine(Offset(center.dx, 0), center, cordPaint);

    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          RoyalTheme.amberGold.withValues(alpha: 0.35),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 34));
    canvas.drawCircle(center, 34, glowPaint);

    final bodyPaint = Paint()..color = RoyalTheme.brightGold.withValues(alpha: 0.78);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: 14, height: 20),
        const Radius.circular(6),
      ),
      bodyPaint,
    );
  }

  Color _topColor() {
    switch (scene) {
      case PalaceScene.interrogationHall:
        return const Color(0xFF16133B);
      case PalaceScene.palaceCourtyard:
        return const Color(0xFF28306E);
      case PalaceScene.victoryStage:
        return const Color(0xFF471A7D);
      case PalaceScene.defeatScene:
        return const Color(0xFF151E34);
      case PalaceScene.nightPalace:
        return const Color(0xFF100B2C);
      case PalaceScene.homePalace:
      case PalaceScene.royalThroneRoom:
      case PalaceScene.chitSelectionRoom:
      case PalaceScene.royalCourtReveal:
        return const Color(0xFF33115E);
    }
  }

  Color _midColor() {
    switch (scene) {
      case PalaceScene.interrogationHall:
        return const Color(0xFF1D224D);
      case PalaceScene.palaceCourtyard:
        return const Color(0xFF1F4E5F);
      case PalaceScene.victoryStage:
        return const Color(0xFF5A218E);
      case PalaceScene.defeatScene:
        return const Color(0xFF1E173B);
      case PalaceScene.nightPalace:
        return const Color(0xFF23134B);
      case PalaceScene.homePalace:
      case PalaceScene.royalThroneRoom:
      case PalaceScene.chitSelectionRoom:
      case PalaceScene.royalCourtReveal:
        return const Color(0xFF230B44);
    }
  }

  Color _bottomColor() => const Color(0xFF130526);

  @override
  bool shouldRepaint(covariant _PalacePainter oldDelegate) =>
      oldDelegate.scene != scene;
}
