# BetWin999 — working rules

## Always ship a Shorebird patch (standing instruction from the owner)

**The owner has given standing permission for Shorebird patches. Never ask for permission before publishing a patch**, not
once per change and not "should I publish?". Just do it and report the patch number afterwards. (Only a new *release* or
a new APK build for a changed version is a separate decision; see the notes below.)

After every change to the app (Dart code or assets), finish the job like this, without asking each time:

1. `flutter analyze` and `flutter test` must pass.
2. Commit and push to the working branch.
3. Publish a Shorebird patch for the **current release version** (the `version:` in `pubspec.yaml`) so that pulling down on
   the Home screen shows the latest update:
   `shorebird patch android --release-version=<version in pubspec.yaml>`
   - Patches only reach apps installed from that same release. Native Android changes, a new plugin with native code, or a
     version bump need a **new release** (`shorebird release android --artifact apk`, bump `version:` first) and a new APK.
     Say so to the owner instead of publishing a patch that cannot work.
   - Shorebird cannot patch `AssetManifest.bin` or `FontManifest.json`. So a **new font family or a new asset file** (image,
     font, json added to `pubspec.yaml`) does NOT reach already-installed apps through a patch; it needs a new release.
     Changing existing Dart code, or the contents of an asset that is already registered, is fine.
   - A new release is a bigger step than a patch: only make one when the owner asks, or when a patch cannot carry the change.
4. Tell the owner which patch number was published and how to get it: pull down on Home (or reopen the app), then close the
   app completely and open it again.

In the app, pulling down on Home calls `patchService.checkAndDownload()` (`lib/bw/updates/patch_service.dart`); a downloaded
patch starts the next time the app is opened from scratch. The "Patch N" label shows which patch is running.

Secrets: never print or commit the Shorebird token or any API key. Never put personal e-mail addresses in the repo.

## Other standing rules

- Built-in games are free-to-play with play coins only. No real money, no cash-out; the coin rate (`lib/bw/coin_rate.dart`)
  is display only. Guests are demo only.
- Do not commit APKs (`*.apk` is git-ignored).
- Do not run `dart format` on all of `lib`.
- Internal names stay as they are: JS channel `KingApp`, `kinggames://close`, package id `com.shikkhaloy`.
