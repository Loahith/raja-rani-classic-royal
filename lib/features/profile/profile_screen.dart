import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Polished royal player profile screen.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF260D49),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: RoyalTheme.royalGold, width: 1.5),
        ),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: RoyalTheme.brightGold),
            SizedBox(width: 10),
            Text(
              'Sign Out?',
              style: TextStyle(
                color: RoyalTheme.creamText,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to sign out? You will continue playing in offline Guest Mode.',
          style: TextStyle(
            color: RoyalTheme.creamText,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Cancel',
              style: TextStyle(color: RoyalTheme.mutedLavender),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RoyalTheme.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final account = AccountScope.of(context);
              await account.signOut();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  AppRoutes.login,
                  (route) => false,
                );
              }
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountController = AccountScope.of(context);
    final profile = accountController.profile;
    final isGuest = accountController.isGuest || profile == null;

    return RoyalScaffold(
      title: 'Player Profile',
      scene: PalaceScene.royalCourtReveal,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Main Profile Card
                Card(
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(
                      color: RoyalTheme.royalGold.withValues(alpha: 0.5),
                      width: 1.5,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        // Avatar with glowing ring
                        Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            RoyalCharacterPortrait(
                              key: const ValueKey('profile_avatar_portrait'),
                              avatarId: profile?.avatarId ?? 'raja',
                              size: 104,
                              isHighlighted: true,
                            ),
                            if (!isGuest)
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: RoyalTheme.brightGold,
                                ),
                                child: const Icon(
                                  Icons.verified_rounded,
                                  size: 18,
                                  color: Color(0xFF1F093D),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Display Name
                        Text(
                          isGuest
                              ? 'Guest Courtier'
                              : profile.displayName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RoyalTheme.creamText,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 4),

                        // Username Handle
                        Text(
                          isGuest
                              ? '@guest'
                              : '@${profile.username}',
                          style: const TextStyle(
                            color: RoyalTheme.brightGold,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Status Badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: RoyalTheme.royalGold.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isGuest
                                    ? Icons.person_outline_rounded
                                    : Icons.shield_rounded,
                                size: 16,
                                color: isGuest
                                    ? RoyalTheme.mutedLavender
                                    : RoyalTheme.brightGold,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                isGuest
                                    ? 'Local Guest Account'
                                    : 'Authenticated Royal Courtier',
                                style: TextStyle(
                                  color: isGuest
                                      ? RoyalTheme.mutedLavender
                                      : RoyalTheme.creamText,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        const Divider(color: Colors.white24),
                        const SizedBox(height: 12),

                        // Profile Details List
                        if (!isGuest) ...[
                          _buildDetailRow(
                            icon: Icons.email_outlined,
                            label: 'Email',
                            value: profile.email ?? 'Verified Account',
                          ),
                          const SizedBox(height: 10),
                          _buildDetailRow(
                            icon: Icons.calendar_month_outlined,
                            label: 'Member Since',
                            value: '${profile.createdAt.day} '
                                '${_monthName(profile.createdAt.month)} '
                                '${profile.createdAt.year}',
                          ),
                          const SizedBox(height: 10),
                          _buildDetailRow(
                            icon: Icons.update_rounded,
                            label: 'Last Updated',
                            value: '${profile.updatedAt.day} '
                                '${_monthName(profile.updatedAt.month)} '
                                '${profile.updatedAt.year}',
                          ),
                        ] else ...[
                          const Text(
                            'You are currently playing in Guest Mode. '
                            'Sign in with Google to persist your avatar, customize your display name, and sync your royal profile.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: RoyalTheme.mutedLavender,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 16),
                          RoyalPrimaryButton(
                            label: 'Log In with Google',
                            icon: Icons.login_rounded,
                            onPressed: () {
                              GameScope.of(context).playUiClick();
                              Navigator.pushNamed(context, AppRoutes.login);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Action Buttons Card
                if (!isGuest) ...[
                  Card(
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RoyalPrimaryButton(
                            key: const ValueKey('profile_edit_button'),
                            label: 'Edit Profile & Display Name',
                            icon: Icons.edit_note_rounded,
                            onPressed: () {
                              GameScope.of(context).playUiClick();
                              Navigator.pushNamed(context, AppRoutes.editProfile);
                            },
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            key: const ValueKey('profile_logout_button'),
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: RoyalTheme.crimsonAlert,
                            ),
                            label: const Text(
                              'Sign Out',
                              style: TextStyle(
                                color: RoyalTheme.crimsonAlert,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () => _confirmLogout(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: RoyalTheme.royalGold),
        const SizedBox(width: 10),
        Text(
          '$label:',
          style: const TextStyle(
            color: RoyalTheme.mutedLavender,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: RoyalTheme.creamText,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  static String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    if (month >= 1 && month <= 12) return months[month - 1];
    return '';
  }
}
