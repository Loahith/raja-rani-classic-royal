import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/models/role.dart';
import '../../shared/widgets/bot_badge.dart';
import '../../shared/widgets/role_badge.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_celebration_overlay.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_chit_card.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Celebratory final podium with animated crown, confetti burst, character art, and scores.
class FinalResultScreen extends StatelessWidget {
  const FinalResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final result = controller.buildMatchResult();
    final winnerNames =
        result.winners.map((player) => player.name).join(' & ');
    final topWinner = result.winners.first;
    final winnerSpecs = result.winners
        .map(
          (w) => RoyalWinnerAvatarSpec(
            avatarId: w.avatarId,
            role: w.avatarRole ??
                result.rankings
                    .firstWhere((r) => r.player.id == w.id)
                    .lastRoundRole ??
                RoleType.raja,
          ),
        )
        .toList(growable: false);

    return RoyalScaffold(
      title: 'Final Royal Standings',
      showBackButton: false,
      scene: PalaceScene.victoryStage,
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: RoyalTheme.royalCardGradient,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: RoyalTheme.royalGold, width: 2),
                ),
                child: Column(
                  children: [
                    RoyalWinnerPortraits(winners: winnerSpecs),
                    const SizedBox(height: 10),
                    Text(
                      result.hasSharedWinners
                          ? 'SHARED WINNERS'
                          : 'ROYAL WINNER',
                      style: const TextStyle(
                        color: RoyalTheme.royalGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      winnerNames,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: RoyalTheme.creamText,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedScoreCounter(
                          targetValue: topWinner.totalScore,
                          style: const TextStyle(
                            color: RoyalTheme.royalGold,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          ' • ${result.roundsPlayed} ${result.roundsPlayed == 1 ? 'Round' : 'Rounds'} Played',
                          style: const TextStyle(
                            color: RoyalTheme.mutedLavender,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: result.rankings.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = result.rankings[index];
                    final role = entry.player.avatarRole ??
                        entry.lastRoundRole ??
                        RoleType.raja;
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: entry.isWinner
                                  ? RoyalTheme.royalGold
                                  : Colors.black.withValues(alpha: 0.50),
                              foregroundColor: entry.isWinner
                                  ? const Color(0xFF1F093D)
                                  : RoyalTheme.creamText,
                              child: Text(
                                '#${entry.rank}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            RoyalCharacterPortrait(
                              role: role,
                              avatarId: entry.player.avatarId,
                              size: 46,
                              isHighlighted: entry.isWinner,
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
                                          entry.player.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: RoyalTheme.creamText,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (entry.player.isBot) ...[
                                        const SizedBox(width: 6),
                                        BotBadge(
                                          profile: entry.player.botProfile,
                                          compact: true,
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (entry.lastRoundRole != null) ...[
                                    const SizedBox(height: 5),
                                    Row(
                                      children: [
                                        RoyalRoleCardThumbnail(
                                          role: entry.lastRoundRole!,
                                          width: 22,
                                          height: 38,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: RoleBadge(
                                            role: entry.lastRoundRole!,
                                            compact: true,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            AnimatedScoreCounter(
                              targetValue: entry.player.totalScore,
                              style: const TextStyle(
                                color: RoyalTheme.royalGold,
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              RoyalPrimaryButton(
                label: 'Play Again',
                icon: Icons.replay_rounded,
                onPressed: () {
                  controller.playUiClick();
                  Navigator.pushReplacementNamed(
                    context,
                    AppRoutes.playerSetup,
                  );
                },
              ),
              const SizedBox(height: 10),
              RoyalSecondaryButton(
                label: 'Return Home',
                icon: Icons.home_rounded,
                onPressed: () {
                  controller.resetToHome();
                  Navigator.pushNamedAndRemoveUntil(
                    context,
                    AppRoutes.home,
                    (_) => false,
                  );
                },
              ),
            ],
          ),
          const RoyalConfettiBurst(),
        ],
      ),
    );
  }
}
