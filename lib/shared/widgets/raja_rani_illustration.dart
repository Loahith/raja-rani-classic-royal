import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// Simple cartoon placeholder emblem depicting Raja and Rani inside a royal arch.
class RajaRaniIllustration extends StatelessWidget {
  const RajaRaniIllustration({super.key, this.height = 185});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF5D26A8),
            Color(0xFF3A166C),
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: RoyalTheme.royalGold.withValues(alpha: 0.65),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: RoyalTheme.royalGold.withValues(alpha: 0.16),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome,
                  color: RoyalTheme.royalGold.withValues(alpha: 0.7),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  'THE ROYAL COURT',
                  style: TextStyle(
                    color: RoyalTheme.royalGold.withValues(alpha: 0.85),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.2,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.auto_awesome,
                  color: RoyalTheme.royalGold.withValues(alpha: 0.7),
                  size: 16,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: const [
                _RoyalCharacterCard(
                  label: 'RAJA',
                  subtitle: '1000 PTS',
                  robeColor: Color(0xFFFFB300),
                  accentColor: Color(0xFFFFE082),
                  icon: Icons.workspace_premium,
                  hasCrown: true,
                ),
                _CenterCrest(),
                _RoyalCharacterCard(
                  label: 'RANI',
                  subtitle: '500 PTS',
                  robeColor: Color(0xFFEC407A),
                  accentColor: Color(0xFFF8BBD0),
                  icon: Icons.diamond,
                  hasCrown: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CenterCrest extends StatelessWidget {
  const _CenterCrest();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RoyalTheme.goldGradient,
            boxShadow: [
              BoxShadow(
                color: RoyalTheme.royalGold.withValues(alpha: 0.35),
                blurRadius: 12,
              ),
            ],
          ),
          child: const Icon(
            Icons.castle,
            color: RoyalTheme.deepPurple,
            size: 26,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          '4–8 PLAYERS',
          style: TextStyle(
            color: RoyalTheme.creamText,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}

class _RoyalCharacterCard extends StatelessWidget {
  const _RoyalCharacterCard({
    required this.label,
    required this.subtitle,
    required this.robeColor,
    required this.accentColor,
    required this.icon,
    required this.hasCrown,
  });

  final String label;
  final String subtitle;
  final Color robeColor;
  final Color accentColor;
  final IconData icon;
  final bool hasCrown;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (hasCrown)
          CustomPaint(
            size: const Size(34, 16),
            painter: _CrownPainter(color: RoyalTheme.royalGold),
          ),
        const SizedBox(height: 2),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [accentColor, robeColor],
            ),
            border: Border.all(color: RoyalTheme.creamText, width: 2),
          ),
          child: Icon(
            icon,
            color: RoyalTheme.deepPurple,
            size: 32,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: RoyalTheme.royalGold,
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(
            color: RoyalTheme.mutedLavender,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(3, 3)
      ..lineTo(size.width * 0.3, size.height * 0.58)
      ..lineTo(size.width * 0.5, 0)
      ..lineTo(size.width * 0.7, size.height * 0.58)
      ..lineTo(size.width - 3, 3)
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color;
}
