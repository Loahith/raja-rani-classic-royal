import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/avatar_catalog.dart';
import '../../core/models/character_expression.dart';
import '../../core/models/role.dart';
import 'role_badge.dart';

/// Reusable circular character avatar portrait with royal frame and graceful
/// vector fallback for cartoon, superhero, and royal role avatars.
class RoyalCharacterPortrait extends StatelessWidget {
  const RoyalCharacterPortrait({
    super.key,
    this.role,
    this.avatarId,
    this.expression = CharacterExpression.idle,
    this.size = 96,
    this.showExpressionBadge = false,
    this.isHighlighted = false,
    this.isTurnActive = false,
    this.isDimmed = false,
  });

  final RoleType? role;
  final String? avatarId;
  final CharacterExpression expression;
  final double size;
  final bool showExpressionBadge;
  final bool isHighlighted;
  final bool isTurnActive;
  final bool isDimmed;

  static const ColorFilter _turnBrightFilter = ColorFilter.matrix(<double>[
    1.22, 0, 0, 0, 32,
    0, 1.22, 0, 0, 32,
    0, 0, 1.22, 0, 32,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _highlightFilter = ColorFilter.matrix(<double>[
    1.08, 0, 0, 0, 10,
    0, 1.08, 0, 0, 10,
    0, 0, 1.08, 0, 10,
    0, 0, 0, 1, 0,
  ]);

  static const ColorFilter _dimmedFilter = ColorFilter.matrix(<double>[
    0.50, 0, 0, 0, 0,
    0, 0.50, 0, 0, 0,
    0, 0, 0.50, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final avatar = AvatarCatalog.find(avatarId: avatarId, role: role);
    final accent = avatar?.accentColor ??
        (role != null ? RoleVisuals.colorFor(role!) : RoyalTheme.royalGold);
    final ringColor = isHighlighted
        ? RoyalTheme.brightGold
        : isDimmed
            ? Colors.white24
            : accent;

    final imagePath = avatar?.assetPath ??
        (role != null
            ? AppAssets.characterMainPortrait(role!)
            : 'assets/images/characters/raja/raja_main.png');

    Widget portraitImage = Image.asset(
      imagePath,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _FallbackCharacterAvatar(
        role: role ?? avatar?.linkedRole ?? RoleType.raja,
        fallbackIcon: avatar?.fallbackIcon,
        accentColor: accent,
        size: size,
      ),
    );

    if (isTurnActive) {
      portraitImage = ColorFiltered(
        colorFilter: _turnBrightFilter,
        child: Stack(
          fit: StackFit.expand,
          children: [
            portraitImage,
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.22),
                      RoyalTheme.brightGold.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    } else if (isDimmed) {
      portraitImage = ColorFiltered(
        colorFilter: _dimmedFilter,
        child: portraitImage,
      );
    } else if (isHighlighted) {
      portraitImage = ColorFiltered(
        colorFilter: _highlightFilter,
        child: portraitImage,
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            accent.withValues(alpha: isDimmed ? 0.12 : 0.28),
            RoyalTheme.deepPurple,
          ],
        ),
        border: Border.all(
          color: ringColor,
          width: isHighlighted ? 2.6 : 1.8,
        ),
        boxShadow: [
          if (!isTurnActive && !isDimmed && isHighlighted)
            BoxShadow(
              color: ringColor.withValues(alpha: 0.50),
              blurRadius: 14,
              spreadRadius: 1,
            ),
        ],
      ),
      child: ClipOval(child: portraitImage),
    );
  }
}

class _FallbackCharacterAvatar extends StatelessWidget {
  const _FallbackCharacterAvatar({
    required this.role,
    required this.size,
    this.fallbackIcon,
    this.accentColor,
  });

  final RoleType role;
  final double size;
  final IconData? fallbackIcon;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? RoleVisuals.colorFor(role);
    final icon = fallbackIcon ?? RoleVisuals.iconFor(role);
    return Container(
      color: const Color(0xFF140524),
      child: Center(
        child: Icon(
          icon,
          size: size * 0.48,
          color: accent,
        ),
      ),
    );
  }
}

/// Avatar & role descriptor for rendering single or shared podium winners.
class RoyalWinnerAvatarSpec {
  const RoyalWinnerAvatarSpec({
    this.avatarId,
    this.role,
  });

  final String? avatarId;
  final RoleType? role;
}

/// Displays either a solo winner portrait or side-by-side portraits for shared winners.
class RoyalWinnerPortraits extends StatelessWidget {
  const RoyalWinnerPortraits({
    super.key,
    required this.winners,
    this.singleSize = 80,
    this.sharedSize = 68,
  });

  final List<RoyalWinnerAvatarSpec> winners;
  final double singleSize;
  final double sharedSize;

  @override
  Widget build(BuildContext context) {
    if (winners.isEmpty) return const SizedBox.shrink();

    if (winners.length == 1) {
      final winner = winners.first;
      return Center(
        child: RoyalCharacterPortrait(
          key: const ValueKey('podium_winner_portrait_0'),
          role: winner.role,
          avatarId: winner.avatarId,
          size: singleSize,
          isHighlighted: true,
        ),
      );
    }

    final size = winners.length > 2 ? (sharedSize - 8.0) : sharedSize;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        for (var i = 0; i < winners.length; i++)
          RoyalCharacterPortrait(
            key: ValueKey('podium_winner_portrait_$i'),
            role: winners[i].role,
            avatarId: winners[i].avatarId,
            size: size,
            isHighlighted: true,
          ),
      ],
    );
  }
}
