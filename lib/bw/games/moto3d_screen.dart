import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../i18n.dart';
import '../sfx.dart';
import 'moto3d_bundle.dart';
import 'moto_game.dart';
import 'play_kit.dart';

/// The bike game. On Android it runs as a real 3D scene (three.js / WebGL, bundled in `assets/moto3d/`); anywhere else, and when the
/// phone cannot do WebGL, the Flutter-drawn game ([MotoGameScreen]) takes over.
class MotoEntry extends StatelessWidget {
  const MotoEntry({super.key});

  /// True where the 3D version can run (the host machine of the tests is not Android, so tests get the Flutter game).
  static bool get has3d => Platform.isAndroid;

  @override
  Widget build(BuildContext context) => has3d ? const Moto3dScreen() : const MotoGameScreen();
}

class Moto3dScreen extends StatefulWidget {
  const Moto3dScreen({super.key});
  @override
  State<Moto3dScreen> createState() => _Moto3dScreenState();
}

class _Moto3dScreenState extends State<Moto3dScreen> {
  late final WebViewController _c;
  StreamSubscription<AccelerometerEvent>? _sub;
  Timer? _timeout;
  bool _ready = false, _failed = false;
  DateTime _lastTilt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B1022))
      ..addJavaScriptChannel('Moto', onMessageReceived: (m) => _onMessage(m.message));
    final platform = _c.platform;
    if (platform is AndroidWebViewController) {
      platform.setMediaPlaybackRequiresUserGesture(false); // the engine sound starts with the countdown
    }
    // the language and the best score travel in the address
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bn = context.tr('en', 'bn') == 'bn';
      final top = MediaQuery.paddingOf(context).top.round();
      // the page is a string inside the app (so a patch can change it); its settings travel in a small script at the top
      final cfg = jsonEncode({'lang': bn ? 'bn' : 'en', 'top': '$top', 'best': '${BestScores.of('moto')}'});
      _c.loadHtmlString(kMoto3dHtml.replaceFirst('<head>', '<head><script>window.__cfg=$cfg;</script>'), baseUrl: 'https://moto3d.olimpin.invalid/');
    });
    _timeout = Timer(const Duration(seconds: 14), () {
      if (!_ready && mounted) setState(() => _failed = true);
    });
    try {
      _sub = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(_onAccel, onError: (_) {}, cancelOnError: false);
    } catch (_) {
      // no motion sensor: a finger drag steers instead
    }
  }

  /// The phone's roll in degrees (positive = right edge down), measured against gravity, so it does not matter how far the phone is
  /// tilted back. Filtering and the steering curve live in the game page.
  void _onAccel(AccelerometerEvent e) {
    if (!_ready) return;
    final now = DateTime.now();
    if (now.difference(_lastTilt).inMilliseconds < 14) return;
    _lastTilt = now;
    final mag = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (mag < 4) return; // in free fall or a hard knock: no usable direction
    final roll = math.asin((-e.x / mag).clamp(-1.0, 1.0)) * 180 / math.pi;
    _c.runJavaScript('window.__roll&&window.__roll(${roll.toStringAsFixed(2)})');
  }

  void _onMessage(String raw) {
    Map<String, dynamic> m;
    try {
      m = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (m['t']) {
      case 'ready':
        _timeout?.cancel();
        if (mounted) setState(() => _ready = true);
      case 'exit':
        if (mounted) Navigator.of(context).maybePop();
      case 'score':
        BestScores.submit('moto', (m['score'] as num?)?.toInt() ?? 0);
      case 'sfx':
        Sfx.play('${m['n']}', volume: .7);
      case 'buzz':
        Sfx.buzz(heavy: true);
      case 'nogl':
        if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const MotoGameScreen(); // no WebGL here: the Flutter-drawn game
    return Scaffold(
      backgroundColor: const Color(0xFF0B1022),
      body: Stack(fit: StackFit.expand, children: [
        WebViewWidget(controller: _c),
        if (!_ready)
          const ColoredBox(
            color: Color(0xFF0B1022),
            child: Center(child: SizedBox(width: 34, height: 34, child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFFFFC21A)))),
          ),
      ]),
    );
  }
}
