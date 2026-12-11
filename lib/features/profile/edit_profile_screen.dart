import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_character_portrait.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Screen allowing players to edit their display name, username, and avatar.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _displayNameController;
  late final TextEditingController _usernameController;

  String? _selectedAvatarId;
  String? _errorMessage;
  bool _isSubmitting = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final profile = AccountScope.of(context).profile;
      _displayNameController = TextEditingController(
        text: profile?.displayName ?? '',
      );
      _usernameController = TextEditingController(
        text: profile?.username ?? '',
      );
      _selectedAvatarId = profile?.avatarId ?? 'raja';
    }
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    setState(() => _errorMessage = null);

    final accountController = AccountScope.of(context);
    final profile = accountController.profile;
    if (profile == null) {
      setState(() => _errorMessage = 'Not authenticated.');
      return;
    }

    final newDisplayName = _displayNameController.text.trim();
    final newUsername = _usernameController.text.trim();

    final nameErr = accountController.validateDisplayName(newDisplayName);
    if (nameErr != null) {
      setState(() => _errorMessage = nameErr);
      return;
    }

    final userErr = accountController.validateUsername(newUsername);
    if (userErr != null) {
      setState(() => _errorMessage = userErr);
      return;
    }

    // Check if anything actually changed
    final nameChanged = newDisplayName != profile.displayName;
    final userChanged = newUsername != profile.username;
    final avatarChanged = _selectedAvatarId != null && _selectedAvatarId != profile.avatarId;

    if (!nameChanged && !userChanged && !avatarChanged) {
      Navigator.pop(context);
      return;
    }

    setState(() => _isSubmitting = true);
    GameScope.of(context).playUiClick();

    final result = await accountController.updateProfile(
      displayName: nameChanged ? newDisplayName : null,
      username: userChanged ? newUsername : null,
      avatarId: avatarChanged ? _selectedAvatarId : null,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: Color(0xFF1B5E20),
        ),
      );
      Navigator.pop(context);
    } else {
      setState(() {
        _errorMessage = result.errorMessage ?? 'Failed to update profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RoyalScaffold(
      title: 'Edit Profile',
      scene: PalaceScene.royalCourtReveal,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 8,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: RoyalTheme.royalGold.withValues(alpha: 0.45),
                  width: 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Avatar display and button to change
                    Center(
                      child: Column(
                        children: [
                          RoyalCharacterPortrait(
                            avatarId: _selectedAvatarId ?? 'raja',
                            size: 92,
                            isHighlighted: true,
                          ),
                          const SizedBox(height: 10),
                          TextButton.icon(
                            key: const ValueKey('edit_choose_avatar_button'),
                            icon: const Icon(
                              Icons.photo_library_rounded,
                              size: 18,
                              color: RoyalTheme.brightGold,
                            ),
                            label: const Text(
                              'Choose New Avatar',
                              style: TextStyle(
                                color: RoyalTheme.brightGold,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () async {
                              GameScope.of(context).playUiClick();
                              final picked = await Navigator.pushNamed<String>(
                                context,
                                AppRoutes.avatarSelection,
                              );
                              if (picked != null && mounted) {
                                setState(() => _selectedAvatarId = picked);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Error Banner
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: RoyalTheme.crimsonAlert.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: RoyalTheme.crimsonAlert),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: RoyalTheme.crimsonAlert,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: RoyalTheme.creamText,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Display Name Field
                    TextField(
                      key: const ValueKey('edit_display_name_field'),
                      controller: _displayNameController,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(color: RoyalTheme.creamText),
                      decoration: const InputDecoration(
                        labelText: 'Display Name',
                        hintText: 'e.g. Maharaja Vikram',
                        prefixIcon: Icon(
                          Icons.badge_outlined,
                          color: RoyalTheme.royalGold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Username Field
                    TextField(
                      key: const ValueKey('edit_username_field'),
                      controller: _usernameController,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(color: RoyalTheme.creamText),
                      decoration: const InputDecoration(
                        labelText: 'Username Handle',
                        hintText: 'e.g. royal_champion',
                        prefixIcon: Icon(
                          Icons.alternate_email_rounded,
                          color: RoyalTheme.royalGold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Save Button
                    RoyalPrimaryButton(
                      key: const ValueKey('edit_save_button'),
                      label: _isSubmitting ? 'Saving Changes...' : 'Save Profile',
                      icon: Icons.check_circle_outline_rounded,
                      onPressed: _isSubmitting ? null : _handleSave,
                    ),
                    const SizedBox(height: 10),

                    // Cancel
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          color: RoyalTheme.mutedLavender,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
