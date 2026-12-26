# Olimpin (formerly KING GAMES): gaming app UI (Flutter)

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
  The app icon is an adaptive icon (full-bleed art, no white plate) with a legacy fallback in `mipmap-*`. The app icon is the Olimpin trophy emblem (`assets/app_icon.png`); the in-app logo is `assets/bw/logo.png`.
- Artwork (logo, nav icons) is in `assets/bw/`. Package id `com.kinggames.app`, app name **Olimpin**.
- Code lives in `lib/bw/` (`theme/palette.dart` holds every colour for both modes). Fonts: Poppins + Hind Siliguri (SIL OFL).
- Run: `flutter pub get && flutter run`. Tests: `flutter test`.


## Moto GP 3D

On Android the bike game is a real 3D scene (three.js, WebGL) shown in a WebView; everywhere else, and on phones without WebGL, the
Flutter-drawn version in `packages/olimpin_moto/lib/src/moto_game.dart` is used. The 3D source is in `moto3d/` (`npm install && npm run build`
writes `assets/moto3d/` and `packages/olimpin_moto/lib/src/moto3d_bundle.dart`, both committed so a normal Flutter build needs no Node). The app loads the page from the Dart string, not from the asset files, so a Shorebird patch can carry changes to the 3D game. Flutter feeds it the phone's tilt and
receives scores, sounds and "exit" over the `Moto` JavaScript channel (`lib/bw/games/moto3d_screen.dart`).

## Repository layout (one app per game)

```
packages/olimpin_core    shared theme, language, sounds, widgets, game frame, 3D art helpers, update service, start screen template
packages/olimpin_chess   the Chess game (used by the hub and by the stand-alone app)
apps/chess               stand-alone "Olimpin Chess" (com.kinggames.chess, own Shorebird app)
lib/                     the Olimpin hub (all games in one app, com.kinggames.app)
tools/                   sync_assets.sh (fonts and sounds into an app), make_icons.py (launcher icon from a hero picture)
```

A new single-game app is: a package with the game, an `apps/<name>` shell (`flutter create`, package id `com.kinggames.<name>`,
`MainActivity.kt` with the sound bridge, `shorebird init`), a `main.dart` that calls `runOlimpinGame(GameAppSpec(...))`, icons from
`tools/make_icons.py`, and `tools/sync_assets.sh <name>` before building.

`tools/new_game_app.py` does all of that for one game (package, app shell, icons, Shorebird app). Mind the Shorebird plan: it allows 5
active apps in total, so a sixth `shorebird init` fails until an app is archived or the plan is upgraded.
