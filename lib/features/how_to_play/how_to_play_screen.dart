import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/game_constants.dart';
import '../../core/models/role.dart';
import '../../shared/widgets/role_badge.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Explains the Raja-first rank-chain & card-swap rules with royal character art.
class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);

    return RoyalScaffold(
      title: 'How to Play',
      scene: PalaceScene.nightPalace,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                const _RuleSectionCard(
                  icon: Icons.groups_rounded,
                  title: '1. Gather 4 to 8 Players',
                  body:
                      'Choose 4 to 8 players, pick royal avatars, customize names and seat order, and pass a single phone around.',
                ),
                const SizedBox(height: 12),
                const _RuleSectionCard(
                  icon: Icons.visibility_off_rounded,
                  title: '2. Secret Chits & Raja Reveal',
                  body:
                      'Each player picks and flips their secret chit privately. Once all chits are sealed, only the Raja (King) is revealed publicly to start the hunt.',
                ),
                const SizedBox(height: 12),
                const _RuleSectionCard(
                  icon: Icons.swap_horiz_rounded,
                  title: '3. Rank Chain & Card Swaps',
                  body:
                      'Raja finds Rani, Rani finds the next rank down, all the way to Police finding Thief.\n\nIf a guess is WRONG, the guesser and chosen player swap cards! The player who receives the higher-rank card takes over searching for that target rank.',
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Royal Cast & Scoring Table',
                          style: TextStyle(
                            color: RoyalTheme.royalGold,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        ...RoleType.values.map((role) {
                          final def = RoleCatalog.of(role);
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                RoyalCharacterPortrait(
                                  role: role,
                                  size: 42,
                                ),
                                const SizedBox(width: 10),
                                RoleBadge(role: role, compact: true),
                                const Spacer(),
                                Text(
                                  def.pointsLabel,
                                  style: const TextStyle(
                                    color: RoyalTheme.creamText,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        const Divider(height: 22),
                        ...GameConstants.rolesByPlayerCount.entries.map((entry) {
                          final names = entry.value
                              .map((r) => RoleCatalog.of(r).displayName)
                              .join(' → ');
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              '${entry.key} Players: $names',
                              style: const TextStyle(
                                color: RoyalTheme.mutedLavender,
                                fontSize: 13,
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const _RuleSectionCard(
                  icon: Icons.emoji_events_rounded,
                  title: '4. Final Cards & Cumulative Winner',
                  body:
                      'At round end, every player scores points for the final card they hold after all swaps! Tied top players share the victory.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          RoyalPrimaryButton(
            label: 'Back to Home',
            icon: Icons.arrow_back_rounded,
            onPressed: () {
              controller.playUiClick();
              Navigator.pop(context);
            },
          ),
        ],
      ),
    );
  }
}

class _RuleSectionCard extends StatelessWidget {
  const _RuleSectionCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: RoyalTheme.royalGold.withValues(alpha: 0.16),
              foregroundColor: RoyalTheme.royalGold,
              child: Icon(icon),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: RoyalTheme.royalGold,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: const TextStyle(
                      color: RoyalTheme.creamText,
                      fontSize: 14,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
