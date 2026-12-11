import '../constants/game_constants.dart';

/// Persisted user preferences for audio, haptics, language, and AI match defaults.
class AppSettings {
  const AppSettings({
    this.musicEnabled = true,
    this.soundEffectsEnabled = true,
    this.hapticsEnabled = true,
    this.musicVolume = 0.7,
    this.sfxVolume = 0.85,
    this.language = GameConstants.defaultLanguage,
    this.autoBotPersonalities = true,
    this.defaultTurnTimerSeconds,
  });

  final bool musicEnabled;
  final bool soundEffectsEnabled;
  final bool hapticsEnabled;
  final double musicVolume;
  final double sfxVolume;
  final String language;
  final bool autoBotPersonalities;
  final int? defaultTurnTimerSeconds;

  AppSettings copyWith({
    bool? musicEnabled,
    bool? soundEffectsEnabled,
    bool? hapticsEnabled,
    double? musicVolume,
    double? sfxVolume,
    String? language,
    bool? autoBotPersonalities,
    int? defaultTurnTimerSeconds,
    bool clearDefaultTurnTimer = false,
  }) {
    return AppSettings(
      musicEnabled: musicEnabled ?? this.musicEnabled,
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      musicVolume: (musicVolume ?? this.musicVolume).clamp(0.0, 1.0),
      sfxVolume: (sfxVolume ?? this.sfxVolume).clamp(0.0, 1.0),
      language: language ?? this.language,
      autoBotPersonalities: autoBotPersonalities ?? this.autoBotPersonalities,
      defaultTurnTimerSeconds: clearDefaultTurnTimer
          ? null
          : (defaultTurnTimerSeconds ?? this.defaultTurnTimerSeconds),
    );
  }
}
