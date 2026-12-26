import 'dart:async';
import 'dart:io' show exit;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

/// What a manual "check for update" found.
enum PatchCheck {
  /// This build has no Shorebird updater (debug build, `flutter build apk`, web, tests).
  unavailable,

  /// The newest patch is already the one running (or waiting for a restart that already happened).
  upToDate,

  /// A newer patch was downloaded. It starts the next time the app is opened from scratch.
  downloaded,

  /// Offline, or the server could not be reached.
  failed,
}

class PatchResult {
  const PatchResult(this.check, {this.current, this.next});
  final PatchCheck check;

  /// Patch number running now (null: the release has no patch yet).
  final int? current;

  /// Patch number that will run after a restart, when [check] is [PatchCheck.downloaded].
  final int? next;
}

/// Over-the-air Dart patches (Shorebird). Shorebird already looks for patches by itself every time the app starts; this adds
/// a manual check (pull down on Home) so a patch can be fetched while the app is open. A downloaded patch never changes the
/// running app: close the app completely and open it again to use it.
abstract class PatchService extends ChangeNotifier {
  /// True only in a build made with `shorebird release`.
  bool get available;

  /// Patch number running now; null when none is installed or the updater is unavailable. Call [load] first.
  int? get currentPatch;

  bool get loaded;

  /// Reads which patch is running (cheap, local). Notifies when done.
  Future<void> load();

  /// Asks the server for a newer patch and downloads it.
  Future<PatchResult> checkAndDownload();
}

class ShorebirdPatchService extends PatchService {
  ShorebirdUpdater? _updater;
  ShorebirdUpdater get _u => _updater ??= ShorebirdUpdater(); // created on first use: nothing touches the updater in tests

  bool _loaded = false;
  int? _current;

  @override
  bool get available {
    try {
      return _u.isAvailable;
    } catch (_) {
      return false;
    }
  }

  @override
  int? get currentPatch => _current;

  @override
  bool get loaded => _loaded;

  @override
  Future<void> load() async {
    try {
      _current = available ? (await _u.readCurrentPatch())?.number : null;
    } catch (_) {
      _current = null;
    }
    _loaded = true;
    notifyListeners();
  }

  @override
  Future<PatchResult> checkAndDownload() async {
    if (!available) return const PatchResult(PatchCheck.unavailable);
    try {
      final status = await _u.checkForUpdate();
      switch (status) {
        case UpdateStatus.unavailable:
          return const PatchResult(PatchCheck.unavailable);
        case UpdateStatus.upToDate:
          await load();
          return PatchResult(PatchCheck.upToDate, current: _current);
        case UpdateStatus.outdated:
          await _u.update();
          final next = (await _u.readNextPatch())?.number;
          await load();
          return PatchResult(PatchCheck.downloaded, current: _current, next: next);
        case UpdateStatus.restartRequired:
          final next = (await _u.readNextPatch())?.number;
          return PatchResult(PatchCheck.downloaded, current: _current, next: next); // fetched earlier, still waiting for a restart
      }
    } catch (_) {
      return PatchResult(PatchCheck.failed, current: _current);
    }
  }
}

/// The one updater the app uses. Tests replace it.
PatchService patchService = ShorebirdPatchService();

/// Closes the app completely. A patch is loaded when the app process starts, so it is not enough to leave the screen: the
/// process has to end. The player then opens the app again from the launcher. Tests replace this.
Future<void> Function() closeApp = _closeAppForReal;

Future<void> _closeAppForReal() async {
  await SystemNavigator.pop(); // closes the screen
  if (kIsWeb) return;
  await Future<void>.delayed(const Duration(milliseconds: 400)); // let the close animation finish
  exit(0); // ends the process so the next launch starts with the new patch
}
