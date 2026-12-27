import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:olimpin_core/olimpin_core.dart';

import '../data/games.dart';
import '../downloads/game_apk.dart';

/// Tapping a game in the lobby: the game is its own app, so this offers its APK instead of opening it here.
Future<void> showGameDownloadDialog(BuildContext context, Game g) {
  return showDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierColor: const Color(0xB0000000),
    builder: (_) => GameDownloadDialog(game: g),
  );
}

enum _Step { checking, ready, unavailable, starting, started, failed }

class GameDownloadDialog extends StatefulWidget {
  const GameDownloadDialog({super.key, required this.game});
  final Game game;

  @override
  State<GameDownloadDialog> createState() => _GameDownloadDialogState();
}

class _GameDownloadDialogState extends State<GameDownloadDialog> {
  _Step _step = _Step.checking;
  int? _bytes;
  bool _copied = false;

  Uri? get _url => apkUrlFor(widget.game.id);

  @override
  void initState() {
    super.initState();
    _probe();
  }

  Future<void> _probe() async {
    final url = _url;
    if (url == null) {
      setState(() => _step = _Step.unavailable);
      return;
    }
    setState(() => _step = _Step.checking);
    final r = await apkDownloader.probe(url);
    if (!mounted) return;
    setState(() {
      _step = r.ok ? _Step.ready : _Step.unavailable;
      _bytes = r.bytes;
    });
  }

  Future<void> _download() async {
    final url = _url;
    if (url == null) return;
    setState(() => _step = _Step.starting);
    try {
      await apkDownloader.start(url: url, fileName: kApkFiles[widget.game.id]!, title: 'Olimpin ${widget.game.name}');
      if (mounted) setState(() => _step = _Step.started);
    } on Object {
      if (mounted) setState(() => _step = _Step.failed);
    }
  }

  void _onCta() {
    switch (_step) {
      case _Step.ready:
        _download();
      case _Step.unavailable:
        _probe();
      case _Step.failed:
        _download();
      case _Step.started:
        Navigator.of(context).pop();
      case _Step.checking:
      case _Step.starting:
        break;
    }
  }

  String _size() => _bytes == null ? '' : ' · ${(_bytes! / 1048576).toStringAsFixed(0)} MB';

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final g = widget.game;
    final name = context.tr(g.name, g.nameBn);
    final busy = _step == _Step.checking || _step == _Step.starting;
    final (status, statusColor) = switch (_step) {
      _Step.checking => (context.tr('Checking the file…', 'ফাইল দেখা হচ্ছে…'), p.textDim),
      _Step.ready => (context.tr('Olimpin ${g.name} app${_size()}', 'অলিম্পিন ${g.nameBn} অ্যাপ${_size()}'), p.textDim),
      _Step.unavailable => (context.tr('The download is not available right now. Check your internet and try again.', 'এখন ডাউনলোড পাওয়া যাচ্ছে না। ইন্টারনেট দেখে আবার চেষ্টা করুন।'), p.danger),
      _Step.starting => (context.tr('Starting the download…', 'ডাউনলোড শুরু হচ্ছে…'), p.textDim),
      _Step.started => (context.tr('Download started. Watch the notification; when it is done, tap it and choose Install.', 'ডাউনলোড শুরু হয়েছে। নোটিফিকেশন দেখুন; শেষ হলে সেটিতে চেপে ইনস্টল করুন।'), p.success),
      _Step.failed => (context.tr('The download could not be started. Try again, or copy the link and open it in a browser.', 'ডাউনলোড শুরু করা যায়নি। আবার চেষ্টা করুন, অথবা লিংক কপি করে ব্রাউজারে খুলুন।'), p.danger),
    };
    final cta = switch (_step) {
      _Step.ready => context.tr('Download APK', 'APK ডাউনলোড'),
      _Step.checking => context.tr('Download APK', 'APK ডাউনলোড'),
      _Step.starting => context.tr('Starting…', 'শুরু হচ্ছে…'),
      _Step.unavailable => context.tr('Try again', 'আবার চেষ্টা'),
      _Step.failed => context.tr('Try again', 'আবার চেষ্টা'),
      _Step.started => context.tr('Done', 'ঠিক আছে'),
    };
    return Dialog(
      key: const ValueKey('game_download_dialog'),
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Glass(
          radius: 30,
          strength: 1.5,
          blur: 8,
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 132,
              height: 132,
              child: Glass(
                radius: 31,
                glow: g.colors.first,
                child: Stack(fit: StackFit.expand, children: [
                  DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(31), gradient: RadialGradient(colors: [g.colors.first.withValues(alpha: .45), g.colors.first.withValues(alpha: 0)]))),
                  Padding(padding: const EdgeInsets.all(8), child: IllustrationView('i_${g.id}', fallback: const SizedBox.shrink())),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            Text(name, key: const ValueKey('dl_title'), textAlign: TextAlign.center, style: TextStyle(color: p.text, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              context.tr('This game is its own app. Download it to play: free, works offline, no real money.', 'এই গেমটি আলাদা অ্যাপ। খেলতে ডাউনলোড করুন: ফ্রি, অফলাইনে চলে, আসল টাকা নেই।'),
              key: const ValueKey('dl_blurb'),
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textDim, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 14),
            Text(status, key: const ValueKey('dl_status'), textAlign: TextAlign.center, style: TextStyle(color: statusColor, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 14),
            Opacity(
              opacity: busy ? .6 : 1,
              // no icon on purpose: a patch cannot add glyphs to the app's icon font, only the release can
              child: GradientButton(key: const ValueKey('dl_cta'), label: cta, height: 50, fontSize: 16, onTap: busy ? null : _onCta),
            ),
            const SizedBox(height: 6),
            Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if (_step == _Step.failed || _step == _Step.unavailable)
                TextButton(
                  key: const ValueKey('dl_copy'),
                  onPressed: () async {
                    final url = _url;
                    if (url == null) return;
                    await Clipboard.setData(ClipboardData(text: url.toString()));
                    if (mounted) setState(() => _copied = true);
                  },
                  child: Text(_copied ? context.tr('Link copied', 'লিংক কপি হয়েছে') : context.tr('Copy link', 'লিংক কপি'), style: TextStyle(color: p.goldText, fontWeight: FontWeight.w700)),
                ),
              if (_step != _Step.started)
                TextButton(key: const ValueKey('dl_cancel'), onPressed: () => Navigator.of(context).pop(), child: Text(context.tr('Not now', 'এখন না'), style: TextStyle(color: p.textDim, fontWeight: FontWeight.w700))),
            ]),
          ]),
        ),
      ),
    );
  }
}
