# My Olympic (formerly KING GAMES): working rules

This is a separate app from BetWin999 (it started as a copy of it). It has its own name, icon and package id
(`com.kinggames.app`). Do not mix the two: never push changes of one project into the other's repository.

## Standing rules

- My Olympic is an entertainment app: free classic games (Carrom, Chess, Billiard, Moto GP, Cards, Archery, Bounce Ball,
  Indoor Cricket, Penalty Kicks) in `lib/bw/games/`. **No casino or betting games** (no slots, roulette, poker, fishing), no real
  money, no cash-out. New games go in `lib/bw/games/`, are registered in `data/games.dart` + `games/game_registry.dart`, and get
  a code-drawn cover in `games/covers.dart` (new image assets would need a new release, so avoid them).
- No accounts, wallet, deposit, referral, bonus or promotion features: this is a free games app. The player's name and best scores live on the
  phone only (`lib/bw/state.dart`, `store.dart`). Theme is navy + gold (`lib/bw/theme/palette.dart`).
- Do not commit APKs (`*.apk` is git-ignored).
- Do not run `dart format` on all of `lib`.
- Secrets: never print or commit a token or API key. Never put personal e-mail addresses in the repo.
- Internal names stay as they are: JS channel `KingApp`, `kinggames://close`.

## Always ship a Shorebird patch (standing instruction from the owner)

My Olympic has its own Shorebird app (`shorebird.yaml`, same Shorebird account as BetWin999 but a different app id; never
mix the two). **The owner has given standing permission for Shorebird patches. Never ask before publishing a patch.**
Just do it and report the patch number afterwards.

After every change to the app (Dart code or already-registered assets):

1. `flutter analyze` and `flutter test` must pass.
2. Commit and push.
3. `shorebird patch android --release-version=<version in pubspec.yaml>` so pulling down on Home shows the update.
   - Patches only reach apps built from that same release. Native Android changes, native plugins or a version bump need a
     **new release** (`shorebird release android --artifact apk`) and a new APK; that is a separate decision for the owner.
   - Shorebird cannot patch `AssetManifest.bin` or `FontManifest.json`: a new font family or new asset file needs a new release.
4. Tell the owner the patch number and how to get it: pull down on Home, tap "Close app" in the dialog, open the app again.

Current release: 1.0.1+2 (patches for it: `--release-version=1.0.1+2`). Older release 1.0.0+1 had patches 1-3.
