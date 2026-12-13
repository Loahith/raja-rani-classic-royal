import '../models/character_expression.dart';
import '../models/role.dart';

/// All background scenes required for Stage 2 palace theming.
enum PalaceScene {
  homePalace,
  royalThroneRoom,
  chitSelectionRoom,
  interrogationHall,
  royalCourtReveal,
  palaceCourtyard,
  victoryStage,
  defeatScene,
  nightPalace,
}

/// All audio cue keys supported by [AudioService].
enum GameSoundEffect {
  uiClick,
  chitShuffle,
  chitSelect,
  cardFlip,
  roleReveal,
  policeSuspense,
  accusation,
  thiefReveal,
  catchSuccess,
  thiefEscape,
  scoreUpdate,
  victoryFanfare,
}

/// Centralized registry for all image, background, card, and audio asset paths.
///
/// Prevents hardcoded asset strings across feature screens and supports clean
/// fallback handling when optional expression sheets are not yet generated.
class AppAssets {
  const AppAssets._();

  static const String homeFrontArtwork = 'assets/backgrounds/home_front.jpg';
  static const String homeFrontWideArtwork =
      'assets/backgrounds/home_front_wide.jpg';
  static const String homeBgPortrait = 'assets/backgrounds/home_bg_portrait.jpg';
  static const String homeBgWide = 'assets/backgrounds/home_bg_wide.jpg';
  static const String fallbackHomePalace = 'assets/backgrounds/home_bg.jpg';
  static const String loadingBgMobile = 'assets/backgrounds/loading_bg_mobile.jpg';
  static const String loadingBgWide = 'assets/backgrounds/loading_bg.jpg';
  static const String cardBackArtwork = 'assets/images/role_cards/card_back.jpg';
  static const String royalCrest = 'assets/images/branding/royal_crest.png';

  static String roleFrontCard(RoleType role) =>
      'assets/images/role_cards/${role.name}_card.jpg';

  static String characterFolder(RoleType role) =>
      'assets/images/characters/${role.name}';

  static String characterMainPortrait(RoleType role) =>
      '${characterFolder(role)}/${role.name}_main.png';

  static String characterExpressionPortrait(
    RoleType role,
    CharacterExpression expression,
  ) {
    if (expression == CharacterExpression.idle) {
      return characterMainPortrait(role);
    }
    return '${characterFolder(role)}/${role.name}_${expression.assetKey}.png';
  }

  static String backgroundForScene(PalaceScene scene) {
    switch (scene) {
      case PalaceScene.homePalace:
        return homeFrontArtwork;
      case PalaceScene.royalThroneRoom:
        return 'assets/images/backgrounds/royal_court_reveal.png';
      case PalaceScene.chitSelectionRoom:
        return 'assets/images/backgrounds/chit_selection_room.png';
      case PalaceScene.interrogationHall:
        return 'assets/images/backgrounds/interrogation_hall.png';
      case PalaceScene.royalCourtReveal:
        return 'assets/images/backgrounds/royal_court_reveal.png';
      case PalaceScene.palaceCourtyard:
        return 'assets/images/backgrounds/palace_courtyard.png';
      case PalaceScene.victoryStage:
        return 'assets/images/backgrounds/victory_stage.png';
      case PalaceScene.defeatScene:
        return 'assets/images/backgrounds/defeat_scene.png';
      case PalaceScene.nightPalace:
        return 'assets/images/backgrounds/night_palace.png';
    }
  }

  static const String musicRoyalPalaceTheme =
      'audio/music/royal_palace_theme.mp3';

  static String sfxRelativePath(GameSoundEffect effect) {
    switch (effect) {
      case GameSoundEffect.uiClick:
        return 'audio/sfx/ui_click.wav';
      case GameSoundEffect.chitShuffle:
        return 'audio/sfx/chit_shuffle.wav';
      case GameSoundEffect.chitSelect:
        return 'audio/sfx/chit_select.wav';
      case GameSoundEffect.cardFlip:
        return 'audio/sfx/card_flip.wav';
      case GameSoundEffect.roleReveal:
        return 'audio/sfx/role_reveal.wav';
      case GameSoundEffect.policeSuspense:
        return 'audio/sfx/police_suspense.wav';
      case GameSoundEffect.accusation:
        return 'audio/sfx/accusation.wav';
      case GameSoundEffect.thiefReveal:
        return 'audio/sfx/thief_reveal.wav';
      case GameSoundEffect.catchSuccess:
        return 'audio/sfx/catch_success.wav';
      case GameSoundEffect.thiefEscape:
        return 'audio/sfx/thief_escape.wav';
      case GameSoundEffect.scoreUpdate:
        return 'audio/sfx/score_update.wav';
      case GameSoundEffect.victoryFanfare:
        return 'audio/sfx/victory_fanfare.wav';
    }
  }
}
