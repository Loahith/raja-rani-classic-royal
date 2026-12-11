import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../ai/bot_decision_service.dart';
import '../constants/app_assets.dart';
import '../models/app_settings.dart';
import '../models/bot_models.dart';
import '../models/game_state.dart';
import '../models/player.dart';
import '../models/round_models.dart';
import '../services/audio_service.dart';
import '../services/dealer_turn_service.dart';
import '../services/haptics_service.dart';
import '../services/match_result_manager.dart';
import '../services/rank_chain_service.dart';
import '../services/round_manager.dart';
import '../services/settings_storage.dart';

/// Local state management controller bridging the widget-free engine, audio, haptics, and UI.
class GameController extends ChangeNotifier {
  GameController({
    RoundManager? roundManager,
    DealerAndTurnService? dealerAndTurnService,
    RankChainService? rankChainService,
    MatchResultManager? matchResultManager,
    SettingsStorage? settingsStorage,
    AudioPlayerService? audioService,
    HapticsService? hapticsService,
    BotDecisionService? botDecisionService,
  })  : _roundManager = roundManager ?? RoundManager(),
        _dealerAndTurnService =
            dealerAndTurnService ?? const DealerAndTurnService(),
        _rankChainService = rankChainService ?? const RankChainService(),
        _matchResultManager =
            matchResultManager ?? const MatchResultManager(),
        _settingsStorage =
            settingsStorage ?? const SharedPreferencesSettingsStorage(),
        _audioService = audioService ?? RoyalAudioService(),
        _hapticsService = hapticsService ?? const HapticsService(),
        _botDecisionService = botDecisionService ?? BotDecisionService();

  final RoundManager _roundManager;
  final DealerAndTurnService _dealerAndTurnService;
  final RankChainService _rankChainService;
  final MatchResultManager _matchResultManager;
  final SettingsStorage _settingsStorage;
  final AudioPlayerService _audioService;
  final HapticsService _hapticsService;
  final BotDecisionService _botDecisionService;

  GameState _state = const GameState();
  AppSettings _settings = const AppSettings();
  bool _settingsLoaded = false;

  GameState get state => _state;
  AppSettings get settings => _settings;
  bool get settingsLoaded => _settingsLoaded;

  Future<void> initialize() async {
    try {
      _settings = await _settingsStorage.load();
    } catch (_) {
      _settings = const AppSettings();
    }
    _settingsLoaded = true;
    _audioService.applySettings(_settings);
    if (_settings.musicEnabled) {
      unawaited(_audioService.ensureMusicPlaying());
    }
    notifyListeners();
  }

  void notifyInteraction({bool fromUserGesture = false}) {
    _audioService.ensureMusicPlaying(fromUserGesture: fromUserGesture);
  }

  void stopMusicOnClose() {
    _audioService.stopMusic();
  }

  void playUiClick() {
    _audioService.ensureMusicPlaying(fromUserGesture: true);
    _audioService.playSfx(GameSoundEffect.uiClick);
    _hapticsService.uiTap(_settings);
  }

  void playShuffleSfx() {
    _audioService.playSfx(GameSoundEffect.chitShuffle);
  }

  void playCardFlipSfx() {
    _audioService.playSfx(GameSoundEffect.cardFlip);
    _hapticsService.cardFlipped(_settings);
  }

  void playScoreUpdateSfx() {
    _audioService.playSfx(GameSoundEffect.scoreUpdate);
  }

  void playVictoryCue() {
    _audioService.playSfx(GameSoundEffect.victoryFanfare);
    _hapticsService.victory(_settings);
  }

  PlayerSetupValidation validatePlayers(List<String> rawNames) =>
      _dealerAndTurnService.validateAndBuildPlayers(rawNames);

  PlayerSetupValidation buildMixedPlayers({
    required int totalPlayers,
    required int humanCount,
    required List<String> rawHumanNames,
    List<String>? humanAvatarIds,
    List<String>? rawBotNames,
    List<String>? botAvatarIds,
    BotDifficulty botDifficulty = BotDifficulty.medium,
    bool autoBotPersonalities = true,
    List<BotPersonality>? customBotPersonalities,
  }) =>
      _dealerAndTurnService.buildMixedPlayers(
        totalPlayers: totalPlayers,
        humanCount: humanCount,
        rawHumanNames: rawHumanNames,
        humanAvatarIds: humanAvatarIds,
        rawBotNames: rawBotNames,
        botAvatarIds: botAvatarIds,
        botDifficulty: botDifficulty,
        autoBotPersonalities: autoBotPersonalities,
        customBotPersonalities: customBotPersonalities,
      );

  List<String> previewPlayerNames(List<String> rawNames) =>
      _dealerAndTurnService.resolveDisplayNames(rawNames);

  List<Player> eligibleTargets() => _rankChainService.eligibleTargets(_state);

  MatchResult buildMatchResult() => _matchResultManager.buildMatchResult(_state);

  void startMatch(
    List<Player> players, {
    int targetRounds = 1,
    int? turnTimerSeconds,
  }) {
    _audioService.ensureMusicPlaying(fromUserGesture: true);
    _state = _roundManager.startMatch(
      players,
      targetRounds: targetRounds,
      turnTimerSeconds: turnTimerSeconds,
    );
    _audioService.playSfx(GameSoundEffect.chitShuffle);
    _hapticsService.chitSelected(_settings);
    notifyListeners();
  }

  void startNextRound() {
    _state = _roundManager.startNextRound(_state);
    _audioService.playSfx(GameSoundEffect.chitShuffle);
    _hapticsService.chitSelected(_settings);
    notifyListeners();
  }

  void beginChitPicking() {
    _audioService.playSfx(GameSoundEffect.uiClick);
    _hapticsService.uiTap(_settings);
    _state = _roundManager.beginChitPicking(_state);
    notifyListeners();
  }

  void pickChit(int chitIndex) {
    _state = _roundManager.pickChit(_state, chitIndex);
    _audioService.playSfx(GameSoundEffect.chitSelect);
    _hapticsService.chitSelected(_settings);
    notifyListeners();
  }

  void revealCurrentChit() {
    _state = _roundManager.revealCurrentChit(_state);
    _audioService.playSfx(GameSoundEffect.cardFlip);
    _audioService.playSfx(GameSoundEffect.roleReveal);
    _hapticsService.cardFlipped(_settings);
    notifyListeners();
  }

  void confirmCurrentChit() {
    _state = _roundManager.confirmCurrentChit(_state);
    if (_state.phase == GamePhase.kingReveal) {
      _audioService.playSfx(GameSoundEffect.policeSuspense);
      _hapticsService.majorReveal(_settings);
    } else {
      _audioService.playSfx(GameSoundEffect.uiClick);
      _hapticsService.uiTap(_settings);
    }
    notifyListeners();
  }

  void beginRankHunt() {
    _audioService.playSfx(GameSoundEffect.policeSuspense);
    _hapticsService.uiTap(_settings);
    _state = _roundManager.beginRankHunt(_state);
    notifyListeners();
  }

  void submitGuess(String guessedPlayerId) {
    _state = _roundManager.submitGuess(_state, guessedPlayerId);
    final outcome = _state.latestGuess;
    _audioService.playSfx(GameSoundEffect.accusation);
    _hapticsService.accusation(_settings);

    if (outcome != null) {
      if (outcome.isCorrect && outcome.nextTargetRole == null) {
        _audioService.playSfx(GameSoundEffect.thiefReveal);
        _audioService.playSfx(GameSoundEffect.catchSuccess);
        _hapticsService.majorReveal(_settings);
      } else if (outcome.isCorrect) {
        _audioService.playSfx(GameSoundEffect.roleReveal);
      } else {
        _audioService.playSfx(GameSoundEffect.thiefEscape);
      }
    }
    notifyListeners();
  }

  void continueAfterFeedback() {
    _state = _roundManager.continueAfterFeedback(_state);
    if (_state.phase == GamePhase.roundResult) {
      _audioService.playSfx(GameSoundEffect.scoreUpdate);
    } else {
      _audioService.playSfx(GameSoundEffect.uiClick);
    }
    _hapticsService.uiTap(_settings);
    notifyListeners();
  }

  void finishMatch() {
    _state = _roundManager.finishMatch(_state);
    _audioService.playSfx(GameSoundEffect.victoryFanfare);
    _hapticsService.victory(_settings);
    notifyListeners();
  }

  void playAgainWithSamePlayers() {
    if (_state.players.isEmpty) return;
    _state = _roundManager.startMatch(
      _state.players,
      targetRounds: _state.targetRounds,
      turnTimerSeconds: _state.turnTimerSeconds,
    );
    _audioService.playSfx(GameSoundEffect.chitShuffle);
    notifyListeners();
  }

  void resetToHome() {
    _state = _roundManager.resetToSetup();
    _audioService.playSfx(GameSoundEffect.uiClick);
    notifyListeners();
  }

  /// Executes a complete, privacy-safe chit pick for the active AI bot picker
  /// without ever exposing its hidden role to the UI.
  int? performBotChitTurn() {
    if (_state.phase != GamePhase.chitSelection) return null;
    final picker = _state.currentPicker;
    if (picker == null || !picker.isBot) return null;

    var next = _state;
    if (next.chitTurnStage == ChitTurnStage.awaitingPrivacyHandoff) {
      next = _roundManager.beginChitPicking(next);
    }
    if (next.chitTurnStage != ChitTurnStage.selectingChit) return null;

    final chosenIndex = _botDecisionService.chooseChitIndex(next.chits);
    next = _roundManager.pickChit(next, chosenIndex);
    next = _roundManager.revealCurrentChit(next);
    next = _roundManager.confirmCurrentChit(next);
    _state = next;

    _audioService.playSfx(GameSoundEffect.chitSelect);
    if (_state.phase == GamePhase.kingReveal) {
      _audioService.playSfx(GameSoundEffect.policeSuspense);
      _hapticsService.majorReveal(_settings);
    }
    notifyListeners();
    return chosenIndex;
  }

  /// Computes a validated AI target decision without modifying game state.
  BotDecision? previewBotGuessDecision() {
    if (_state.phase != GamePhase.rankHunt) return null;
    final searcher = _state.currentSearcherPlayer;
    if (searcher == null || !searcher.isBot) return null;
    return _botDecisionService.decideGuess(state: _state, botPlayer: searcher);
  }

  /// Computes and submits a validated AI bot guess if it is currently a bot's turn.
  BotDecision? executeBotGuessTurn({String? preferredTargetId}) {
    if (_state.phase != GamePhase.rankHunt) return null;
    final searcher = _state.currentSearcherPlayer;
    if (searcher == null || !searcher.isBot) return null;

    final decision = _botDecisionService.decideGuess(
      state: _state,
      botPlayer: searcher,
    );
    final chosenTargetId = (preferredTargetId != null &&
            eligibleTargets().any((p) => p.id == preferredTargetId))
        ? preferredTargetId
        : decision.targetPlayerId;
    submitGuess(chosenTargetId);
    return BotDecision(
      targetPlayerId: chosenTargetId,
      confidence: decision.confidence,
      reasoningTag: decision.reasoningTag,
    );
  }

  /// Auto-resolves the active turn when an optional local turn timer expires.
  void submitTimeoutFallbackGuess({Random? random}) {
    if (_state.phase != GamePhase.rankHunt) return;
    final searcher = _state.currentSearcherPlayer;
    if (searcher == null) return;

    if (searcher.isBot) {
      executeBotGuessTurn();
      return;
    }

    final targets = eligibleTargets();
    if (targets.isEmpty) return;
    final rng = random ?? Random();
    final fallbackTarget = targets[rng.nextInt(targets.length)];
    submitGuess(fallbackTarget.id);
  }

  Duration thinkingDelayForBot(Player botPlayer) {
    final profile = botPlayer.botProfile;
    if (profile == null) {
      return const Duration(milliseconds: 2400);
    }
    return _botDecisionService.computeThinkingDelay(
      profile.difficulty,
      profile.personality,
    );
  }

  Future<void> setAutoBotPersonalities(bool auto) async {
    _settings = _settings.copyWith(autoBotPersonalities: auto);
    notifyListeners();
    await _persistSettings();
  }

  Future<void> setDefaultTurnTimerSeconds(int? seconds) async {
    _settings = (seconds == null || seconds <= 0)
        ? _settings.copyWith(clearDefaultTurnTimer: true)
        : _settings.copyWith(defaultTurnTimerSeconds: seconds);
    notifyListeners();
    await _persistSettings();
  }

  Future<void> setMusicEnabled(bool enabled) async {
    _settings = _settings.copyWith(musicEnabled: enabled);
    _audioService.applySettings(_settings);
    if (enabled) {
      unawaited(_audioService.ensureMusicPlaying(fromUserGesture: true));
    }
    notifyListeners();
    await _persistSettings();
  }

  Future<void> setSoundEffectsEnabled(bool enabled) async {
    _settings = _settings.copyWith(soundEffectsEnabled: enabled);
    _audioService.applySettings(_settings);
    if (enabled) {
      _audioService.playSfx(GameSoundEffect.uiClick);
    }
    notifyListeners();
    await _persistSettings();
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    _settings = _settings.copyWith(hapticsEnabled: enabled);
    if (enabled) {
      _hapticsService.uiTap(_settings);
    }
    notifyListeners();
    await _persistSettings();
  }

  Future<void> setMusicVolume(double volume) async {
    _settings = _settings.copyWith(musicVolume: volume);
    _audioService.applySettings(_settings);
    notifyListeners();
    await _persistSettings();
  }

  Future<void> setSfxVolume(double volume) async {
    _settings = _settings.copyWith(sfxVolume: volume);
    _audioService.applySettings(_settings);
    notifyListeners();
    await _persistSettings();
  }

  Future<void> setLanguage(String language) async {
    _settings = _settings.copyWith(language: language);
    notifyListeners();
    await _persistSettings();
  }

  Future<void> _persistSettings() async {
    try {
      await _settingsStorage.save(_settings);
    } catch (_) {}
  }

  @override
  void dispose() {
    _audioService.dispose();
    super.dispose();
  }
}
