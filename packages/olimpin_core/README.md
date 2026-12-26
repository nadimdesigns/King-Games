# olimpin_core

What every Olimpin game app shares. Pure Dart/Flutter, no native code, no bundled assets.

| Area | Files |
|---|---|
| Language (`context.tr`, `LangScope`) | `src/i18n.dart` |
| Sounds and haptics (`Sfx`) | `src/sfx.dart` |
| Small key-value store (`kv`, `MemoryKv` for tests) | `src/store.dart` |
| Theme and colours | `src/theme/` |
| Glass, tap and layout widgets, motion, background | `src/widgets/` |
| Game frame, `BestScores` | `src/games/play_kit.dart` |
| Ball physics, 3D mesh and illustration helpers | `src/games/{ball_physics,mesh3d,render3d,illustrate}.dart` |
| Shorebird update check (`patchService`) | `src/updates/patch_service.dart` |

Import everything with `import 'package:olimpin_core/olimpin_core.dart';`.

## What the host app must provide

* `assets/sfx/*.wav`, loaded by `Sfx` through `rootBundle` under exactly that path, and the SoundPool code in `MainActivity.kt`
  (channel used by `Sfx`; see `android/app/src/main/kotlin/.../MainActivity.kt`).
* Fonts Poppins, Hind Siliguri and Comfortaa under those family names.

The asset paths are deliberately NOT prefixed with `packages/olimpin_core/`: a Shorebird patch cannot change the asset manifest of
an app that is already installed, so an app released before this package existed would lose its sounds and fonts if the code asked
for new keys.
