# My Olympic (formerly KING GAMES): gaming app UI (Flutter)

A Flutter app with free classic games (no casino, no betting, no money), in **light and dark mode** with a navy-and-gold look.
There are no accounts and no backend: the player's name and best scores are kept on the phone only.

- Tabs: Home (category tiles, game grid, news ticker), Scores (best score per game), Profile (name, games played, theme and language). All games are
  also under Home -> View all games (filters, search).
- Light / dark follows the phone; override it (and the language) from the hamburger menu on Home or the gear on Profile.
- Bangla and English: Settings can force one language everywhere.
- **Playable free games** (`lib/bw/games/`), all offline, no money involved. Each game keeps its own best score (shown in the header):
  Carrom (flick the striker against the computer), Chess (full rules, three AI levels, undo), Billiard (9-ball, 15 shots), Moto GP Rush (endless lane racer),
  Crazy Eights (cards vs the computer), Archery (hold to steady, wind), Bounce Ball (steer a bouncing ball up), Indoor Cricket (timing chase, 12 balls) and
  Penalty Kicks (5 kicks against a diving keeper). Covers are drawn in code (`games/covers.dart`), the catalogue is `data/games.dart` and
  `games/game_registry.dart` maps each id to its screen. Chess rules are checked with perft tests (`test/chess_engine_test.dart`); every game has a smoke test
  in `test/games_test.dart`. Sounds are small synthesized WAVs in `assets/sfx/` played through a tiny native SoundPool (`MainActivity.kt`).
- Launch: native splash (`drawable/launch_background.xml`, Android 12 splash theme in `values-v31`) followed by an animated Flutter splash (`screens/splash_screen.dart`).
  The app icon is an adaptive icon (full-bleed art, no white plate) with a legacy fallback in `mipmap-*`. The app icon is the My Olympic trophy emblem (`assets/app_icon.png`); the in-app logo is `assets/bw/logo.png`.
- Artwork (logo, nav icons) is in `assets/bw/`. Package id `com.kinggames.app`, app name **My Olympic**.
- Code lives in `lib/bw/` (`theme/palette.dart` holds every colour for both modes). Fonts: Poppins + Hind Siliguri (SIL OFL).
- Run: `flutter pub get && flutter run`. Tests: `flutter test`.
