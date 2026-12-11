import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../constants/app_assets.dart';
import '../models/app_settings.dart';

/// Manages looping royal background music and overlap-safe sound effects.
abstract class AudioPlayerService {
  void applySettings(AppSettings settings);
  Future<void> ensureMusicPlaying({bool fromUserGesture = false});
  Future<void> stopMusic();
  Future<void> playSfx(GameSoundEffect effect);
  Future<void> dispose();
}

/// Production [AudioPlayerService] backed by `audioplayers`.
class RoyalAudioService implements AudioPlayerService {
  RoyalAudioService({this.enablePlatformAudio = true});

  final bool enablePlatformAudio;
  AudioPlayer? _musicPlayer;
  AudioPlayer? _sfxPlayer;
  AppSettings _settings = const AppSettings();
  bool _musicStarted = false;
  bool _musicSyncInFlight = false;
  bool _musicModeConfigured = false;
  bool _hasUserGesture = !kIsWeb;
  bool _audioContextConfigured = false;
  final Map<GameSoundEffect, DateTime> _lastPlayedAt = {};

  static const Duration _sfxDebounce = Duration(milliseconds: 80);

  AudioPlayer _getOrCreateMusicPlayer() {
    return _musicPlayer ??= AudioPlayer();
  }

  AudioPlayer _getOrCreateSfxPlayer() {
    return _sfxPlayer ??= AudioPlayer();
  }

  Future<void> _configureAudioContexts() async {
    if (kIsWeb || _audioContextConfigured) return;
    _audioContextConfigured = true;
    try {
      final mixContext = AudioContextConfig(
        focus: AudioContextConfigFocus.mixWithOthers,
      ).build();
      await AudioPlayer.global
          .setAudioContext(mixContext)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Ignore on platforms/browsers that do not require AudioContext config.
    }
  }

  Future<void> _resetMusicPlayer() async {
    _musicStarted = false;
    _musicModeConfigured = false;
    final stale = _musicPlayer;
    _musicPlayer = null;
    if (stale != null) {
      try {
        await stale.dispose().timeout(const Duration(seconds: 1));
      } catch (_) {}
    }
  }

  @override
  void applySettings(AppSettings settings) {
    final prevMusicEnabled = _settings.musicEnabled;
    final prevMusicVol = _settings.musicVolume;
    _settings = settings;

    if (!enablePlatformAudio) return;

    if (!settings.musicEnabled) {
      _pauseMusic();
    } else if (!prevMusicEnabled || prevMusicVol != settings.musicVolume) {
      _syncMusicVolumeOrStart();
    }
  }

  @override
  Future<void> ensureMusicPlaying({bool fromUserGesture = false}) async {
    if (fromUserGesture) {
      _hasUserGesture = true;
    }
    if (!enablePlatformAudio || !_settings.musicEnabled) return;
    if (kIsWeb && !_hasUserGesture) {
      // Defer creating Web AudioContext until the first real user gesture so
      // Chrome does not leave AudioContext suspended or reject play().
      return;
    }
    if (_musicSyncInFlight) return;
    _musicSyncInFlight = true;
    try {
      await _configureAudioContexts();
      final player = _getOrCreateMusicPlayer();
      if (!_musicModeConfigured) {
        await player
            .setReleaseMode(ReleaseMode.loop)
            .timeout(const Duration(seconds: 3));
        _musicModeConfigured = true;
      }

      if (_musicStarted && player.state == PlayerState.playing) {
        await player.setVolume(_settings.musicVolume);
        return;
      }

      if (_musicStarted && player.state == PlayerState.paused) {
        await player.setVolume(_settings.musicVolume);
        await player.resume().timeout(const Duration(seconds: 4));
        if (player.state == PlayerState.playing) {
          return;
        }
      }

      await player
          .play(
            AssetSource(AppAssets.musicRoyalPalaceTheme),
            volume: _settings.musicVolume,
          )
          .timeout(const Duration(seconds: 6));
      _musicStarted = player.state == PlayerState.playing;
    } catch (e) {
      debugPrint('[RoyalAudioService] Music playback retry needed: $e');
      await _resetMusicPlayer();
    } finally {
      _musicSyncInFlight = false;
    }
  }

  @override
  Future<void> stopMusic() async {
    _musicStarted = false;
    try {
      await _musicPlayer?.stop();
    } catch (_) {}
  }

  Future<void> _pauseMusic() async {
    try {
      await _musicPlayer?.pause();
    } catch (_) {}
  }

  Future<void> _syncMusicVolumeOrStart() async {
    try {
      if (_musicStarted && _musicPlayer?.state == PlayerState.playing) {
        await _musicPlayer?.setVolume(_settings.musicVolume);
      } else {
        await ensureMusicPlaying(fromUserGesture: _hasUserGesture);
      }
    } catch (_) {}
  }

  @override
  Future<void> playSfx(GameSoundEffect effect) async {
    if (!enablePlatformAudio || !_settings.soundEffectsEnabled) return;
    if (_settings.sfxVolume <= 0.0) return;
    if (kIsWeb && !_hasUserGesture) return;

    final now = DateTime.now();
    final last = _lastPlayedAt[effect];
    if (last != null && now.difference(last) < _sfxDebounce) {
      return;
    }
    _lastPlayedAt[effect] = now;

    try {
      await _configureAudioContexts();
      final player = _getOrCreateSfxPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.stop();
      await player
          .play(
            AssetSource(AppAssets.sfxRelativePath(effect)),
            volume: _settings.sfxVolume,
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // Gracefully ignore missing plugin/audio contexts.
    }
  }

  @override
  Future<void> dispose() async {
    _musicStarted = false;
    _musicModeConfigured = false;
    try {
      await _musicPlayer?.stop();
      await _musicPlayer?.dispose();
      await _sfxPlayer?.stop();
      await _sfxPlayer?.dispose();
    } catch (_) {}
  }
}

/// No-op [AudioPlayerService] used in unit and widget tests.
class NoopAudioService implements AudioPlayerService {
  final List<GameSoundEffect> playedEffects = [];
  AppSettings? lastAppliedSettings;
  int ensureMusicCalls = 0;
  int stopMusicCalls = 0;

  @override
  void applySettings(AppSettings settings) {
    lastAppliedSettings = settings;
  }

  @override
  Future<void> ensureMusicPlaying({bool fromUserGesture = false}) async {
    ensureMusicCalls++;
  }

  @override
  Future<void> stopMusic() async {
    stopMusicCalls++;
  }

  @override
  Future<void> playSfx(GameSoundEffect effect) async {
    playedEffects.add(effect);
  }

  @override
  Future<void> dispose() async {}
}
