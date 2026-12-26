import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Short game sounds. The WAVs in `assets/sfx/` are handed to a small native SoundPool (see MainActivity.kt), so there is no plugin.
/// Everything is best-effort: on web, in tests or if anything fails, sounds are silently skipped.
class Sfx {
  Sfx._();

  static const _channel = MethodChannel('king/sfx');
  static const names = [
    'tick',
    'chip',
    'card',
    'shoot',
    'coin',
    'spin',
    'win_small',
    'win_big',
    'intro',
  ];

  /// The speaker button in the game header toggles this.
  static final ValueNotifier<bool> enabled = ValueNotifier(true);

  static bool _started = false;
  static bool _ok = true;

  static Future<void> init() async {
    if (_started) return;
    _started = true;
    try {
      for (final n in names) {
        final d = await rootBundle.load('assets/sfx/$n.wav');
        await _channel.invokeMethod<void>('load', {
          'name': n,
          'bytes': d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes),
        });
      }
    } catch (_) {
      _ok = false;
    }
  }

  static void play(String name, {double volume = 1}) {
    if (!enabled.value || !_ok) return;
    if (!_started) init();
    _channel
        .invokeMethod<void>('play', {'name': name, 'volume': volume})
        .catchError((Object _) {
          _ok = false;
        });
  }

  static void buzz({bool heavy = false}) =>
      heavy ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
}
