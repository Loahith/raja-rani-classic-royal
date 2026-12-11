import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_assets.dart';
import '../../core/constants/game_constants.dart';
import '../../core/models/custom_card_models.dart';
import '../../shared/widgets/royal_buttons.dart';
import '../../shared/widgets/royal_scaffold.dart';

/// Persistent audio, volume, vibration, and language settings screen.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = GameScope.of(context);
    final customCards = CustomCardScope.of(context);
    final settings = controller.settings;

    return RoyalScaffold(
      title: 'Settings',
      scene: PalaceScene.nightPalace,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        SwitchListTile(
                          key: const ValueKey('settings_music_switch'),
                          title: const Text(
                            'Background Music',
                            style: TextStyle(
                              color: RoyalTheme.creamText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const Text(
                            'Royal palace ambient theme',
                            style: TextStyle(color: RoyalTheme.mutedLavender),
                          ),
                          secondary: const Icon(
                            Icons.music_note_rounded,
                            color: RoyalTheme.royalGold,
                          ),
                          value: settings.musicEnabled,
                          onChanged: controller.setMusicEnabled,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              const Text(
                                'Music Volume',
                                style: TextStyle(
                                  color: RoyalTheme.mutedLavender,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Expanded(
                                child: Slider(
                                  key: const ValueKey(
                                    'settings_music_volume_slider',
                                  ),
                                  value: settings.musicVolume,
                                  onChanged: settings.musicEnabled
                                      ? controller.setMusicVolume
                                      : null,
                                ),
                              ),
                              SizedBox(
                                width: 42,
                                child: Text(
                                  '${(settings.musicVolume * 100).round()}%',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: RoyalTheme.royalGold,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 12),
                        SwitchListTile(
                          key: const ValueKey('settings_sfx_switch'),
                          title: const Text(
                            'Sound Effects',
                            style: TextStyle(
                              color: RoyalTheme.creamText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const Text(
                            'Chits, flips, accusations & fanfare',
                            style: TextStyle(color: RoyalTheme.mutedLavender),
                          ),
                          secondary: const Icon(
                            Icons.volume_up_rounded,
                            color: RoyalTheme.royalGold,
                          ),
                          value: settings.soundEffectsEnabled,
                          onChanged: controller.setSoundEffectsEnabled,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              const Text(
                                'SFX Volume',
                                style: TextStyle(
                                  color: RoyalTheme.mutedLavender,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Expanded(
                                child: Slider(
                                  key: const ValueKey(
                                    'settings_sfx_volume_slider',
                                  ),
                                  value: settings.sfxVolume,
                                  onChanged: settings.soundEffectsEnabled
                                      ? controller.setSfxVolume
                                      : null,
                                ),
                              ),
                              SizedBox(
                                width: 42,
                                child: Text(
                                  '${(settings.sfxVolume * 100).round()}%',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    color: RoyalTheme.royalGold,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(height: 12),
                        SwitchListTile(
                          key: const ValueKey('settings_haptics_switch'),
                          title: const Text(
                            'Vibration / Haptics',
                            style: TextStyle(
                              color: RoyalTheme.creamText,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: const Text(
                            'Tactile pulse on chits, flips & reveals',
                            style: TextStyle(color: RoyalTheme.mutedLavender),
                          ),
                          secondary: const Icon(
                            Icons.vibration_rounded,
                            color: RoyalTheme.royalGold,
                          ),
                          value: settings.hapticsEnabled,
                          onChanged: controller.setHapticsEnabled,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    key: const ValueKey('settings_custom_cards_tile'),
                    leading: const Icon(
                      Icons.style_rounded,
                      color: RoyalTheme.brightGold,
                    ),
                    title: const Text(
                      'Custom Photo Cards',
                      style: TextStyle(
                        color: RoyalTheme.creamText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${customCards.mode.displayName} • ${customCards.state.savedCount}/8 customized',
                      style: const TextStyle(color: RoyalTheme.mutedLavender),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: RoyalTheme.royalGold,
                    ),
                    onTap: () {
                      controller.playUiClick();
                      Navigator.pushNamed(context, AppRoutes.customCards);
                    },
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.language_rounded,
                              color: RoyalTheme.royalGold,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Language',
                              style: TextStyle(
                                color: RoyalTheme.creamText,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: settings.language,
                          dropdownColor: const Color(0xEE120422),
                          decoration: const InputDecoration(
                            labelText: 'Display Language',
                          ),
                          items: GameConstants.supportedLanguages
                              .map(
                                (lang) => DropdownMenuItem<String>(
                                  value: lang,
                                  child: Text(lang),
                                ),
                              )
                              .toList(growable: false),
                          onChanged: (value) {
                            if (value != null) {
                              controller.setLanguage(value);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          RoyalPrimaryButton(
            label: 'Done',
            icon: Icons.check_rounded,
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
