import 'package:shared_preferences/shared_preferences.dart';

import '../constants/game_constants.dart';
import '../models/app_settings.dart';

/// Abstraction for persisting [AppSettings] locally on device.
abstract class SettingsStorage {
  Future<AppSettings> load();
  Future<void> save(AppSettings settings);
}

/// Persists settings using [SharedPreferences].
class SharedPreferencesSettingsStorage implements SettingsStorage {
  const SharedPreferencesSettingsStorage();

  static const String _musicEnabledKey = 'rr_music_enabled';
  static const String _sfxEnabledKey = 'rr_sfx_enabled';
  static const String _hapticsEnabledKey = 'rr_haptics_enabled';
  static const String _musicVolumeKey = 'rr_music_volume';
  static const String _sfxVolumeKey = 'rr_sfx_volume';
  static const String _languageKey = 'rr_language';
  static const String _autoBotPersonalitiesKey = 'rr_bot_auto_personalities';
  static const String _turnTimerSecondsKey = 'rr_turn_timer_seconds';

  @override
  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final savedLanguage = prefs.getString(_languageKey);
    final language =
        (savedLanguage != null &&
                GameConstants.supportedLanguages.contains(savedLanguage))
            ? savedLanguage
            : GameConstants.defaultLanguage;
    final timerRaw = prefs.getInt(_turnTimerSecondsKey);

    return AppSettings(
      musicEnabled: prefs.getBool(_musicEnabledKey) ?? true,
      soundEffectsEnabled: prefs.getBool(_sfxEnabledKey) ?? true,
      hapticsEnabled: prefs.getBool(_hapticsEnabledKey) ?? true,
      musicVolume: (prefs.getDouble(_musicVolumeKey) ?? 0.7).clamp(0.0, 1.0),
      sfxVolume: (prefs.getDouble(_sfxVolumeKey) ?? 0.85).clamp(0.0, 1.0),
      language: language,
      autoBotPersonalities: prefs.getBool(_autoBotPersonalitiesKey) ?? true,
      defaultTurnTimerSeconds: (timerRaw != null && timerRaw > 0) ? timerRaw : null,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await Future.wait([
      prefs.setBool(_musicEnabledKey, settings.musicEnabled),
      prefs.setBool(_sfxEnabledKey, settings.soundEffectsEnabled),
      prefs.setBool(_hapticsEnabledKey, settings.hapticsEnabled),
      prefs.setDouble(_musicVolumeKey, settings.musicVolume),
      prefs.setDouble(_sfxVolumeKey, settings.sfxVolume),
      prefs.setString(_languageKey, settings.language),
      prefs.setBool(_autoBotPersonalitiesKey, settings.autoBotPersonalities),
      if (settings.defaultTurnTimerSeconds != null &&
          settings.defaultTurnTimerSeconds! > 0)
        prefs.setInt(_turnTimerSecondsKey, settings.defaultTurnTimerSeconds!)
      else
        prefs.remove(_turnTimerSecondsKey),
    ]);
  }
}

/// Lightweight in-memory settings storage for unit and widget tests.
class InMemorySettingsStorage implements SettingsStorage {
  InMemorySettingsStorage([AppSettings initial = const AppSettings()])
      : _settings = initial;

  AppSettings _settings;

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
  }
}
