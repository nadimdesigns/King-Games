# Olimpin (formerly KING GAMES): gaming app UI (Flutter)

A Flutter app with free classic games (no casino, no betting, no money), in **light and dark mode** with a navy-and-gold look.
There are no accounts and no backend: the player's name and best scores are kept on the phone only.

- Tabs: Home (category tiles, game grid, news ticker), Scores (best score per game), Profile (name, games played, theme and language). All games are
  also under Home -> View all games (filters, search).
- Light / dark follows the phone; override it (and the language) from the hamburger menu on Home or the gear on Profile.
- Bangla and English: Settings can force one language everywhere.
- **The ten free games are their own apps** (no casino, no money, all offline): Carrom, Chess (full rules, three AI levels, undo), Billiard (9-ball),
  Moto GP Rush, Crazy Eights, Marriage 29, Archery, Bounce Ball, Indoor Cricket and Penalty Kicks. The hub does not play them: tapping a game shows a
  dialog with a *Download APK* button, which fetches that game's APK with Android's DownloadManager (`lib/bw/downloads/game_apk.dart`; the files are in
  `downloads/`, served by raw.githubusercontent.com, so the repository has to be public). That keeps the hub small and fast. Covers are drawn in code
  (`games/covers.dart`), the catalogue is `data/games.dart`. Each game's code is a package in `packages/`, tested there; `tools/all_games` runs the
  tests that cover all ten together (`cd tools/all_games && flutter test`). Sounds are small synthesized WAVs in `assets/sfx/` played through a tiny native SoundPool (`MainActivity.kt`).
- Launch: native splash (`drawable/launch_background.xml`, Android 12 splash theme in `values-v31`) followed by an animated Flutter splash (`screens/splash_screen.dart`).
  The app icon is an adaptive icon (full-bleed art, no white plate) with a legacy fallback in `mipmap-*`. The app icon is the Olimpin trophy emblem (`assets/app_icon.png`); the in-app logo is `assets/bw/logo.png`.
- Artwork (logo, nav icons) is in `assets/bw/`. Package id `com.kinggames.app`, app name **Olimpin**.
- Code lives in `lib/bw/` (`theme/palette.dart` holds every colour for both modes). Fonts: Poppins + Hind Siliguri (SIL OFL).
- Run: `flutter pub get && flutter run`. Tests: `flutter test`.


## Moto GP 3D

On Android the bike game is a real 3D scene (three.js, WebGL) shown in a WebView; everywhere else, and on phones without WebGL, the
Flutter-drawn version in `packages/olimpin_moto/lib/src/moto_game.dart` is used. The 3D source is in `moto3d/` (`npm install && npm run build`
writes `moto3d/dist/` and `packages/olimpin_moto/lib/src/moto3d_bundle.dart`, both committed so a normal Flutter build needs no Node). The app loads the page from the Dart string, not from the asset files, so a Shorebird patch can carry changes to the 3D game. Flutter feeds it the phone's tilt and
receives scores, sounds and "exit" over the `Moto` JavaScript channel (`packages/olimpin_moto/lib/src/moto3d_screen.dart`). This is part of the stand-alone Moto GP app; the hub no longer contains it.

## Repository layout (one app per game)

```
packages/olimpin_core    shared theme, language, sounds, widgets, game frame, 3D art helpers, update service, start screen template
packages/olimpin_<game>  one package per game (used by its stand-alone app)
apps/chess               stand-alone "Olimpin Chess" (com.kinggames.chess, own Shorebird app)
lib/                     the Olimpin hub (lobby + download dialog, com.kinggames.app; no game code)
downloads/               the ten game APKs the hub downloads
tools/all_games          developer-only package that tests all games together
tools/                   sync_assets.sh (fonts and sounds into an app), make_icons.py (launcher icon from a hero picture)
```

A new single-game app is: a package with the game, an `apps/<name>` shell (`flutter create`, package id `com.kinggames.<name>`,
`MainActivity.kt` with the sound bridge, `shorebird init`), a `main.dart` that calls `runOlimpinGame(GameAppSpec(...))`, icons from
`tools/make_icons.py`, and `tools/sync_assets.sh <name>` before building.

`tools/new_game_app.py` does all of that for one game (package, app shell, icons, Shorebird app). Mind the Shorebird plan: it allows 5
active apps in total, so a sixth `shorebird init` fails until an app is archived or the plan is upgraded.
