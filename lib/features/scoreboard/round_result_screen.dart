import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../shared/widgets/bot_badge.dart';
import '../../shared/widgets/role_badge.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_celebration_overlay.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_chit_card.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Displays the royal round scoreboard with character portraits and animated score count-up.
class RoundResultScreen extends StatelessWidget {
  const RoundResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final summary = controller.state.latestRoundSummary;

    if (summary == null) {
      return const RoyalScaffold(
        title: 'Round Result',
        showBackButton: false,
        scene: PalaceScene.royalCourtReveal,
        body: Center(child: Text('No round summary available.')),
      );
    }

    final thiefCaught = summary.thiefCaught;
    final targetRounds = controller.state.targetRounds;
    final currentRound = summary.roundNumber;
    final isMatchComplete = controller.state.isMatchComplete;

    return RoyalScaffold(
      title: targetRounds > 1
          ? 'Round $currentRound of $targetRounds Results'
          : 'Round $currentRound Results',
      showBackButton: false,
      scene:
          thiefCaught ? PalaceScene.royalCourtReveal : PalaceScene.defeatScene,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    thiefCaught
                        ? Icons.verified_rounded
                        : Icons.running_with_errors_rounded,
                    color: thiefCaught
                        ? RoyalTheme.emeraldSuccess
                        : RoyalTheme.crimsonAlert,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          thiefCaught
                              ? 'Royal Chain Complete — Thief Caught!'
                              : 'Royal Chain Complete — Thief Escaped!',
                          style: TextStyle(
                            color: thiefCaught
                                ? RoyalTheme.emeraldSuccess
                                : RoyalTheme.crimsonAlert,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              itemCount: summary.playerScores.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final entry = summary.playerScores[index];
                final player = controller.state.playerById(entry.playerId);
                final avatarRole = player?.avatarRole ?? entry.role;

                return Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        RoyalCharacterPortrait(
                          role: avatarRole,
                          avatarId: player?.avatarId,
                          size: 52,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      entry.playerName,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: RoyalTheme.creamText,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  if (player?.isBot == true) ...[
                                    const SizedBox(width: 6),
                                    BotBadge(
                                      profile: player?.botProfile,
                                      compact: true,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  RoyalRoleCardThumbnail(
                                    role: entry.role,
                                    width: 24,
                                    height: 42,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: RoleBadge(
                                      role: entry.role,
                                      compact: true,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            AnimatedScoreCounter(
                              targetValue: entry.pointsEarned,
                              prefix: '+',
                              style: const TextStyle(
                                color: RoyalTheme.royalGold,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AnimatedScoreCounter(
                              targetValue: entry.cumulativeScore,
                              prefix: 'Total: ',
                              suffix: '',
                              style: const TextStyle(
                                color: RoyalTheme.mutedLavender,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          if (!isMatchComplete) ...[
            RoyalPrimaryButton(
              key: const ValueKey('next_round_button'),
              label: 'Next Round (${currentRound + 1} of $targetRounds)',
              icon: Icons.arrow_forward_rounded,
              onPressed: () {
                controller.startNextRound();
                Navigator.pushReplacementNamed(context, AppRoutes.chitSelection);
              },
            ),
            const SizedBox(height: 10),
            RoyalSecondaryButton(
              key: const ValueKey('finish_match_early_button'),
              label: 'End Match Early & View Standings',
              icon: Icons.emoji_events_rounded,
              onPressed: () {
                controller.finishMatch();
                Navigator.pushReplacementNamed(context, AppRoutes.finalResult);
              },
            ),
          ] else ...[
            RoyalPrimaryButton(
              key: const ValueKey('continue_final_results_button'),
              label: 'Continue to Final Results',
              icon: Icons.emoji_events_rounded,
              onPressed: () {
                controller.finishMatch();
                Navigator.pushReplacementNamed(context, AppRoutes.finalResult);
              },
            ),
            const SizedBox(height: 10),
            RoyalSecondaryButton(
              label: 'Play Another Round (Same Players)',
              icon: Icons.replay_rounded,
              onPressed: () {
                controller.startNextRound();
                Navigator.pushReplacementNamed(context, AppRoutes.chitSelection);
              },
            ),
          ],
        ],
      ),
    );
  }
}
