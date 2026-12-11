# RAJA RANI : CLASSIC ROYAL (Stage 2)

Stage 2 visual, character art, animation, and audio upgrade for **Raja Rani: Classic Royal**, built with Flutter, Dart, and Material 3.

## Stage 1 & Stage 2 Features
- **Home Screen:** Royal front-page artwork (`assets/backgrounds/home_front.jpg`) with entrance fade-in, subtle ambient glow, hover/click animations, and audio/haptics.
- **2D Indian Royal Character Art System:** Original bust portraits for all 8 roles (`Raja`, `Rani`, `Rajkumar`, `Mantri`, `Senapati`, `Soldier`, `Police`, `Thief`) with dynamic expression overlays across 10 moods (`idle`, `happy`, `angry`, `suspicious`, `thinking`, `shocked`, `laughing`, `sad`, `confident`, `celebration`) in [royal_character_portrait.dart](lib/shared/widgets/royal_character_portrait.dart).
- **Palace Backdrops:** Dedicated `PalaceBackdrop` scene switcher combining generated PNG palace scenes (`royal_throne_room.png`, `chit_selection_room.png`) and layered Indian royal vector palace fallbacks for remaining scenes. See [ASSET_CHECKLIST.md](ASSET_CHECKLIST.md) for asset status and generation prompts.
- **Player Setup:** 4–8 players, add/remove controls, character avatar selector, custom/default names, seat reordering, and validation.
- **Secret Chit System & Rank-Chain Gameplay:** Animated chit shuffle & 3D flip reveal, Raja-first rank hunt (`Raja → Rani → ... → Police → Thief`), wrong-guess card swaps with private peek, and final-card scoring.
- **Celebrations & Scoreboard:** Animated score count-up, winning crown, and confetti burst.
- **Functional Audio, Haptics & Persistence:** Bundled original `.wav` royal music loop + 12 game SFX cues, volume sliders, vibration toggle, and `SharedPreferences` local persistence.

## Prerequisites
- Flutter SDK (3.50+ / Dart 3.14+)
- Android SDK / Android Studio (required only for building Android APKs or running on Android emulators/devices)

## Setup & Run Instructions
```bash
# 1. Fetch dependencies
flutter pub get

# 2. Run static analysis
flutter analyze

# 3. Run all unit and widget tests
flutter test

# 4. Run on Chrome or connected Android device
flutter run -d chrome
```

## Build Commands
```bash
# Android Debug APK (requires Android SDK)
flutter build apk --debug

# Web Release Bundle
flutter build web --release
```
