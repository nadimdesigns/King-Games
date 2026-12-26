import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../store.dart';
import 'play_kit.dart';

/// For the stand-alone game apps (the Olimpin hub keeps its scores inside the player profile): loads the saved best scores and
/// stores every new one. Call once from `main()` before `runApp`.
Future<void> persistBestScores({String key = 'king_best'}) async {
  if (_saver != null) BestScores.notifier.removeListener(_saver!);
  _saver = null;
  try {
    final raw = await kv.read(key);
    if (raw != null) {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      BestScores.notifier.value = {for (final e in m.entries) e.key: (e.value as num).toInt()};
    }
  } catch (_) {
    // a damaged save is ignored: scores start from zero
  }
  void save() => kv.write(key, jsonEncode(BestScores.notifier.value));
  _saver = save;
  BestScores.notifier.addListener(save);
}

VoidCallback? _saver;

/// Language and colour mode survive restarts in the stand-alone apps.
///
/// Returns true when a saved value was found and applied.
Future<bool> persistPrefs<T>(ValueNotifier<T> mode, {required String key, required List<T> values}) async {
  var found = false;
  try {
    final raw = await kv.read(key);
    final i = values.indexWhere((v) => '$v' == raw);
    if (i >= 0) {
      mode.value = values[i];
      found = true;
    }
  } catch (_) {}
  mode.addListener(() => kv.write(key, '${mode.value}'));
  return found;
}
