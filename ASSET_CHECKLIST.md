# Stage 2 Asset Checklist & Generation Prompts

## 1. Completed Original Assets

### Character Main Portraits (`assets/images/characters/<role>/`)
- `assets/images/characters/raja/raja_main.png` (Generated 2D Indian royal cartoon bust portrait)
- `assets/images/characters/rani/rani_main.png` (Generated 2D Indian royal cartoon bust portrait)
- `assets/images/characters/rajkumar/rajkumar_main.png` (Generated 2D Indian royal cartoon bust portrait)
- `assets/images/characters/mantri/mantri_main.png` (Generated 2D Indian royal cartoon bust portrait)
- `assets/images/characters/senapati/senapati_main.png` (Generated 2D Indian royal cartoon bust portrait)
- `assets/images/characters/soldier/soldier_main.png` (Generated 2D Indian royal cartoon bust portrait)
- `assets/images/characters/police/police_main.png` (Generated 2D Indian royal cartoon bust portrait)
- `assets/images/characters/thief/thief_main.png` (Generated 2D Indian royal cartoon bust portrait)

### Backgrounds (`assets/backgrounds/` & `assets/images/backgrounds/`)
- `assets/backgrounds/home_front.jpg` (User-provided portrait front page artwork)
- `assets/backgrounds/home_front_wide.jpg` (User-provided 16:9 widescreen front page artwork)
- `assets/backgrounds/home_bg.jpg` (Royal throne room backdrop)
- `assets/images/backgrounds/royal_throne_room.png` (Generated 9:16 Indian durbar hall)
- `assets/images/backgrounds/chit_selection_room.png` (Generated 9:16 palace chamber with velvet table)
- `assets/images/role_cards/card_back.jpg` (User-provided golden royal card-back artwork, watermark-cleaned)
- `assets/images/role_cards/raja_card.jpg`, `rani_card.jpg`, `rajkumar_card.jpg`, `mantri_card.jpg`, `senapati_card.jpg`, `soldier_card.jpg`, `police_card.jpg`, `thief_card.jpg` (User-provided golden role front cards, watermark-cleaned)

### Original Synthesized Audio (`assets/audio/music/` & `assets/audio/sfx/`)
- `assets/audio/music/royal_palace_theme.wav`
- `assets/audio/sfx/ui_click.wav`
- `assets/audio/sfx/chit_shuffle.wav`
- `assets/audio/sfx/chit_select.wav`
- `assets/audio/sfx/card_flip.wav`
- `assets/audio/sfx/role_reveal.wav`
- `assets/audio/sfx/police_suspense.wav`
- `assets/audio/sfx/accusation.wav`
- `assets/audio/sfx/thief_reveal.wav`
- `assets/audio/sfx/catch_success.wav`
- `assets/audio/sfx/thief_escape.wav`
- `assets/audio/sfx/score_update.wav`
- `assets/audio/sfx/victory_fanfare.wav`

---

## 2. Placeholder / Fallback Assets Still Needed for Full Final PNG Coverage

> Currently, `PalaceBackdrop` renders multi-layered vector Indian palace architecture for the 6 scenes below, and `RoyalCharacterPortrait` renders dynamic expression overlays/badges on top of `<role>_main.png`. Drop PNGs into the exact paths below and `AppAssets` will automatically pick them up with zero code changes.

### Remaining Palace Backgrounds (`assets/images/backgrounds/`)
1. `interrogation_hall.png`
   - **Prompt:** `Vertical 9:16 2D Indian royal cartoon game background of a royal investigation hall in deep purple, navy, and gold lighting, carved arches, subtle spotlight atmosphere, calm uncluttered center for suspect cards, no characters, no text.`
2. `royal_court_reveal.png`
   - **Prompt:** `Vertical 9:16 2D Indian royal cartoon game background of a royal court stage with parted purple and crimson velvet curtains, golden spotlight beams, carved pillars, uncluttered center, no characters, no text.`
3. `palace_courtyard.png`
   - **Prompt:** `Vertical 9:16 2D Indian royal cartoon game background of a sunlit Indian palace courtyard with scalloped sandstone arches, royal purple banners, emerald palms, turquoise fountain, uncluttered center, no characters, no text.`
4. `victory_stage.png`
   - **Prompt:** `Vertical 9:16 2D Indian royal cartoon game background of a celebratory Indian palace stage with golden light rays, marigold garlands, glowing purple and gold banners, ornate dais, uncluttered center, no characters, no text.`
5. `defeat_scene.png`
   - **Prompt:** `Vertical 9:16 2D Indian royal cartoon game background of a moody twilight Indian palace corridor in deep indigo purple and cool teal shadows, dim brass lanterns, uncluttered center, no characters, no text.`
6. `night_palace.png`
   - **Prompt:** `Vertical 9:16 2D Indian royal cartoon game background of a serene starlit Indian palace terrace at night with crescent moon, deep royal purple sky, warm hanging lanterns, uncluttered center, no characters, no text.`

### Per-Character Expression Variant PNGs (`assets/images/characters/<role>/<role>_<expression>.png`)
Optional dedicated facial expression renders for `happy`, `angry`, `suspicious`, `thinking`, `shocked`, `laughing`, `sad`, `confident`, `celebration`:
- **Prompt Template:** `Same 2D Indian royal cartoon bust character <ROLE> (<COSTUME DETAILS>) on solid deep purple (#240B46) background, bold outlines, vibrant flat shading, showing a clear <EXPRESSION> facial expression and pose, no text, no watermark.`

### Card, Gameplay, UI & Branding Artwork (`assets/images/role_cards/`, `gameplay/`, `ui/`, `branding/`)
- Currently rendered via reusable custom Flutter vector frames (`FoldedChitTile`, `RoyalRoleCard`, `RoyalCharacterPortrait`, `AnimatedWinningCrown`).
- Dedicated ornamental PNG frames (`chit_folded.png`, `chit_open.png`, `winner_podium.png`, `game_logo.png`) can be added under `assets/images/role_cards/`, `assets/images/gameplay/`, `assets/images/ui/`, and `assets/images/branding/`.
