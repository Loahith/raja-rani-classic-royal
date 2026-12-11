import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// Transparent typographic crest rendering the golden royal crown,
/// metallic "RAJA RANI" serif title, and "CLASSIC" subtitle with zero background box.
class RoyalCrestHeader extends StatelessWidget {
  const RoyalCrestHeader({
    super.key,
    this.titleKey,
    this.scale = 1.0,
    this.subtitle = 'CLASSIC',
  });

  final Key? titleKey;
  final double scale;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final titleSize = 27.0 * scale;
    final subSize = 11.5 * scale;
    final crownWidth = 42.0 * scale;
    final crownHeight = 26.0 * scale;
    final lineWidth = 46.0 * scale;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _GoldHairline(width: lineWidth, fadeLeft: true),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10 * scale),
              child: CustomPaint(
                size: Size(crownWidth, crownHeight),
                painter: _RoyalCrownPainter(),
              ),
            ),
            _GoldHairline(width: lineWidth, fadeLeft: false),
          ],
        ),
        SizedBox(height: 6 * scale),
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFF8D6),
              RoyalTheme.brightGold,
              RoyalTheme.royalGold,
              Color(0xFFD48806),
            ],
            stops: [0.0, 0.35, 0.7, 1.0],
          ).createShader(bounds),
          blendMode: BlendMode.srcIn,
          child: Text(
            'RAJA RANI',
            key: titleKey,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontFamily: 'Georgia',
              fontFamilyFallback: const ['Times New Roman', 'serif'],
              fontSize: titleSize,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.2 * scale,
              height: 1.05,
              shadows: const [
                Shadow(
                  color: Color(0xAA0E031E),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 5 * scale),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _GoldHairline(width: lineWidth * 0.72, fadeLeft: true),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 10 * scale),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: RoyalTheme.creamText,
                  fontFamily: 'Georgia',
                  fontFamilyFallback: const ['Times New Roman', 'serif'],
                  fontSize: subSize,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 5.0 * scale,
                  shadows: const [
                    Shadow(
                      color: Color(0xAA0E031E),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
            _GoldHairline(width: lineWidth * 0.72, fadeLeft: false),
          ],
        ),
      ],
    );
  }
}

class _GoldHairline extends StatelessWidget {
  const _GoldHairline({
    required this.width,
    required this.fadeLeft,
  });

  final double width;
  final bool fadeLeft;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 1.3,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: fadeLeft
              ? [
                  Colors.transparent,
                  RoyalTheme.brightGold.withValues(alpha: 0.85),
                ]
              : [
                  RoyalTheme.brightGold.withValues(alpha: 0.85),
                  Colors.transparent,
                ],
        ),
      ),
    );
  }
}

class _RoyalCrownPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final crownPath = Path()
      ..moveTo(w * 0.14, h * 0.82)
      ..lineTo(w * 0.06, h * 0.30)
      ..lineTo(w * 0.30, h * 0.56)
      ..lineTo(w * 0.50, h * 0.16)
      ..lineTo(w * 0.70, h * 0.56)
      ..lineTo(w * 0.94, h * 0.30)
      ..lineTo(w * 0.86, h * 0.82)
      ..close();

    final glowPaint = Paint()
      ..color = RoyalTheme.brightGold.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(crownPath, glowPaint);

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFF5B8),
          RoyalTheme.brightGold,
          RoyalTheme.amberGold,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(crownPath, fillPaint);

    // Subtle dark base rim
    final rimPaint = Paint()
      ..color = const Color(0xFF9C6500)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.16, h * 0.88),
      Offset(w * 0.84, h * 0.88),
      rimPaint,
    );

    // Crown pearl tips
    final pearlPaint = Paint()..color = const Color(0xFFFFF8D6);
    final tips = [
      Offset(w * 0.06, h * 0.27),
      Offset(w * 0.27, h * 0.22),
      Offset(w * 0.50, h * 0.13),
      Offset(w * 0.73, h * 0.22),
      Offset(w * 0.94, h * 0.27),
    ];
    for (var i = 0; i < tips.length; i++) {
      final radius = i == 2 ? w * 0.055 : w * 0.04;
      canvas.drawCircle(tips[i], radius, pearlPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
