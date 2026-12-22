# 👑 RAJA RANI : CLASSIC ROYAL

### A Royal Multiplayer Card Game

RAJA RANI : CLASSIC ROYAL is a digital adaptation of the traditional Raja Rani card game, bringing classic royal gameplay to Android with an engaging interface, character animations, multiplayer rooms, bots, and online gameplay.

The game combines traditional role-based guessing with a modern gaming experience, allowing friends and players from different locations to play together.

**Project Status:** Completed

---

## 🎮 Game Features

### 1. Royal Home Screen
- Royal-themed home screen with custom artwork.
- Animated screen transitions.
- Ambient visual effects.
- Interactive buttons and navigation.
- Audio and haptic feedback.

### 2. Royal Characters
- Eight unique royal characters:
  - Raja
  - Rani
  - Rajkumar
  - Mantri
  - Senapati
  - Soldier
  - Police
  - Thief
- Original character portraits.
- Multiple character expressions and moods.
- Custom character card presentation.

### 3. Player Management
- Support for 4–8 players.
- Add and remove players.
- Custom player names.
- Avatar selection.
- Player seat reordering.
- Automatic bot support when there are fewer than four human players.

### 4. Secret Chit System
- Randomized role distribution.
- Animated card shuffling.
- 3D card flip animations.
- Private role reveals.
- Secret role information for each player.

### 5. Royal Gameplay
- Traditional role-based guessing system.
- Raja begins the guessing round.
- Role progression follows the royal hierarchy.
- Wrong guesses trigger the card-swapping mechanic.
- Private card peeking.
- Final role reveal and score calculation.

### 6. Scoring and Results
- Automatic score calculation.
- Animated scoreboard.
- Score count-up effects.
- Winner announcement.
- Crown celebration effects.
- Confetti animations.

### 7. Online Multiplayer
- Online multiplayer rooms.
- Room creation and joining.
- Player readiness management.
- Real-time game communication.
- Player reconnection support.
- Room management and bot support.

### 8. Audio and Haptics
- Original royal background music.
- Game sound effects.
- Music and sound volume controls.
- Vibration settings.
- Shared preference-based settings persistence.

### 9. Customization
- Custom player avatars.
- Custom card image support.
- Image processing for custom character cards.
- Shared custom card images within online rooms.

---

## 🛠️ Technology Stack

| Component | Technology |
|---|---|
| Mobile application | Flutter |
| Programming language | Dart |
| Backend | Node.js |
| Backend language | TypeScript |
| Real-time communication | Socket.IO |
| Authentication | Supabase |
| Database / backend services | Supabase |
| Local preferences | SharedPreferences |
| Build platform | Android |

---

## 🎨 Design

The application uses a royal-inspired visual theme.

| Element | Color |
|---|---|
| Main background | `#160E29` |
| Card background | `#251B3D` |
| Royal gold | `#F5B82E` |
| Primary text | White |
| Secondary text | Light Gray |

The interface combines royal artwork, animated cards, character portraits, and smooth transitions.

---

## 📁 Project Structure

```text
raja_rani_classic_royal/
│
├── android/
├── assets/
│   ├── backgrounds/
│   ├── characters/
│   ├── audio/
│   └── ...
│
├── lib/
│   ├── core/
│   ├── features/
│   └── shared/
│
├── server/
│   ├── src/
│   ├── tests/
│   └── package.json
│
├── web/
├── test/
├── pubspec.yaml
└── README.md
```

---

## ⚙️ Requirements

- Flutter SDK
- Dart SDK
- Node.js and npm
- Android SDK
- Supabase project credentials
- Git

---

## 🚀 Installation and Setup

### 1. Clone the repository

```bash
git clone https://github.com/Loahith/raja-rani-classic-royal.git
```

```bash
cd raja-rani-classic-royal
```

### 2. Install Flutter dependencies

```bash
flutter pub get
```

### 3. Configure the backend

Navigate to the server directory:

```bash
cd server
```

<<<<<<< HEAD
Install dependencies:

```bash
npm ci
```

Configure your environment variables using the provided `.env.example` file. Add your Supabase project credentials and the required application settings.

### 4. Start the backend

For development:

```bash
npm run dev
```

### 5. Run the application

Open another terminal in the project root:

```bash
flutter run
```

---

## 📦 Build APK

To generate a release APK:

```bash
flutter build apk --release
```

The generated APK will be available at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

---

## 🧪 Testing

Run Flutter analysis:

```bash
flutter analyze
```

Run Flutter tests:

```bash
flutter test
```

Run backend tests from the `server` directory:

```bash
npm test
```

Build the backend:

```bash
npm run build
```

---

## 🌐 Online Multiplayer

The project includes a Node.js backend for online multiplayer functionality.

The backend supports room management, player connections, game events, reconnection handling, and bot-related operations.

Online multiplayer requires the backend to be running and the Supabase configuration to be valid.

---


## 👨‍💻 Developer

**Loahith V**

GitHub: [@Loahith](https://github.com/Loahith)

Project Repository: [RAJA RANI : CLASSIC ROYAL](https://github.com/Loahith/raja-rani-classic-royal)

---

## 🏆 Project Completion

RAJA RANI : CLASSIC ROYAL brings a traditional Indian card game into a modern digital format, combining royal-themed visuals, interactive gameplay, character customization, and online multiplayer.

**A classic royal game, reimagined for the digital world.**

👑 *RAJA RANI : CLASSIC ROYAL*

---

## 📄 License

This project is licensed under the MIT License.

You are free to use, copy, modify, merge, publish, distribute, sublicense, and sell copies of this software, subject to the conditions of the MIT License.

See the [LICENSE](LICENSE) file for full details.

