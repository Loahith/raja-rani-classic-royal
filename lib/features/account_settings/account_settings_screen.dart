import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Screen managing player account details, security credentials, and identity.
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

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
          'Are you sure you want to sign out? You can continue playing in offline Guest Mode.',
          style: TextStyle(color: RoyalTheme.creamText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: RoyalTheme.mutedLavender)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: RoyalTheme.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await AccountScope.of(context).signOut();
              if (context.mounted) {
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  AppRoutes.login,
                  (r) => false,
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
      title: 'Account Settings',
      scene: PalaceScene.nightPalace,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Account Identity Card
                Card(
                  elevation: 6,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(
                      color: RoyalTheme.royalGold.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.badge_rounded, color: RoyalTheme.royalGold),
                            SizedBox(width: 8),
                            Text(
                              'Account Identity',
                              style: TextStyle(
                                color: RoyalTheme.royalGold,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            RoyalCharacterPortrait(
                              avatarId: profile?.avatarId ?? 'raja',
                              size: 56,
                              isHighlighted: true,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isGuest
                                        ? 'Guest Mode'
                                        : profile.displayName,
                                    style: const TextStyle(
                                      color: RoyalTheme.creamText,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isGuest
                                        ? 'Local player'
                                        : '@${profile.username}',
                                    style: const TextStyle(
                                      color: RoyalTheme.brightGold,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (!isGuest && profile.email != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      profile.email!,
                                      style: const TextStyle(
                                        color: RoyalTheme.mutedLavender,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (!isGuest) ...[
                          const SizedBox(height: 16),
                          const Divider(color: Colors.white24),
                          const SizedBox(height: 8),
                          Text(
                            'User ID: ${profile.id}',
                            style: const TextStyle(
                              color: RoyalTheme.mutedLavender,
                              fontSize: 11,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Profile Management Card
                if (!isGuest) ...[
                  Card(
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(
                              Icons.edit_note_rounded,
                              color: RoyalTheme.brightGold,
                            ),
                            title: const Text(
                              'Edit Profile & Username',
                              style: TextStyle(
                                color: RoyalTheme.creamText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: const Text(
                              'Update your public display name and handle',
                              style: TextStyle(
                                color: RoyalTheme.mutedLavender,
                                fontSize: 12,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: RoyalTheme.royalGold,
                            ),
                            onTap: () {
                              GameScope.of(context).playUiClick();
                              Navigator.pushNamed(context, AppRoutes.editProfile);
                            },
                          ),
                          const Divider(color: Colors.white12),
                          ListTile(
                            leading: const Icon(
                              Icons.face_retouching_natural_rounded,
                              color: RoyalTheme.brightGold,
                            ),
                            title: const Text(
                              'Change Profile Avatar',
                              style: TextStyle(
                                color: RoyalTheme.creamText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: const Text(
                              'Select from Royal, Superhero & Cartoon avatars',
                              style: TextStyle(
                                color: RoyalTheme.mutedLavender,
                                fontSize: 12,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 14,
                              color: RoyalTheme.royalGold,
                            ),
                            onTap: () {
                              GameScope.of(context).playUiClick();
                              Navigator.pushNamed(
                                context,
                                AppRoutes.avatarSelection,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Sign Out Button
                  Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextButton.icon(
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: RoyalTheme.crimsonAlert,
                        ),
                        label: const Text(
                          'Sign Out of Royal Account',
                          style: TextStyle(
                            color: RoyalTheme.crimsonAlert,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        onPressed: () => _confirmLogout(context),
                      ),
                    ),
                  ),
                ] else ...[
                  Card(
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.person_pin_rounded,
                            size: 48,
                            color: RoyalTheme.royalGold,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Play in Guest Mode',
                            style: TextStyle(
                              color: RoyalTheme.creamText,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'You do not need an account to play local Pass & Play matches. '
                            'Sign in if you would like your royal identity and avatar to sync across devices.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: RoyalTheme.mutedLavender,
                              fontSize: 13,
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
}
