import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/models/bot_models.dart';

/// Compact royal badge identifying an AI-controlled player alongside optional difficulty/personality info.
class BotBadge extends StatelessWidget {
  const BotBadge({
    super.key,
    this.profile,
    this.compact = false,
  });

  final BotProfile? profile;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final label = (profile == null || compact)
        ? 'AI'
        : 'AI • ${profile!.personality.displayName}';

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: RoyalTheme.royalGold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: RoyalTheme.royalGold.withValues(alpha: 0.72),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.smart_toy_rounded,
            size: compact ? 11 : 13,
            color: RoyalTheme.brightGold,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: RoyalTheme.brightGold,
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
