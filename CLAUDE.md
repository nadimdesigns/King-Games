# KING GAMES: working rules

This is a separate app from BetWin999 (it started as a copy of it). It has its own name, icon and package id
(`com.kinggames.app`). Do not mix the two: never push changes of one project into the other's repository.

## Standing rules

- Built-in games are free-to-play with play coins only. No real money, no cash-out; the coin rate (`lib/bw/coin_rate.dart`)
  is display only. Guests are demo only.
- Do not commit APKs (`*.apk` is git-ignored).
- Do not run `dart format` on all of `lib`.
- Secrets: never print or commit a token or API key. Never put personal e-mail addresses in the repo.
- Internal names stay as they are: JS channel `KingApp`, `kinggames://close`.

## Over-the-air updates (Shorebird)

The code has pull-down update support (`lib/bw/updates/patch_service.dart`), but **no Shorebird app exists for KING GAMES yet**
(there is no `shorebird.yaml`). Until the owner creates one (`shorebird init` + `shorebird release android`), pulling down
on Home just says that updates only work in the installed release app. Never reuse BetWin999's Shorebird app id here.
Once a Shorebird app exists, patches follow the same rule as in the BetWin999 project: after each change run analyze and
test, commit, push, and publish `shorebird patch android --release-version=<version in pubspec.yaml>` without asking.
A new font or asset file needs a new release, not a patch (Shorebird cannot patch `AssetManifest.bin` / `FontManifest.json`).
