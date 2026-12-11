import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/models/role.dart';

/// Visual helpers and reusable role badge widget for Stage 1 placeholder icons.
class RoleVisuals {
  const RoleVisuals._();

  static IconData iconFor(RoleType role) {
    switch (role) {
      case RoleType.raja:
        return Icons.workspace_premium;
      case RoleType.rani:
        return Icons.diamond;
      case RoleType.rajkumar:
        return Icons.auto_awesome;
      case RoleType.mantri:
        return Icons.menu_book;
      case RoleType.senapati:
        return Icons.shield;
      case RoleType.soldier:
        return Icons.security;
      case RoleType.police:
        return Icons.local_police;
      case RoleType.thief:
        return Icons.masks;
    }
  }

  static Color colorFor(RoleType role) =>
      Color(RoleCatalog.of(role).accentHex);
}

/// Compact badge showing a role's icon and name.
class RoleBadge extends StatelessWidget {
  const RoleBadge({
    super.key,
    required this.role,
    this.compact = false,
  });

  final RoleType role;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final def = RoleCatalog.of(role);
    final accent = RoleVisuals.colorFor(role);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            RoleVisuals.iconFor(role),
            color: accent,
            size: compact ? 16 : 19,
          ),
          const SizedBox(width: 6),
          Text(
            def.displayName,
            style: TextStyle(
              color: RoyalTheme.creamText,
              fontWeight: FontWeight.w700,
              fontSize: compact ? 12 : 14,
            ),
          ),
        ],
      ),
    );
  }
}
