import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../data/games.dart';
import '../i18n.dart';
import '../games/game_registry.dart';
import 'game_provider.dart';
import 'models.dart';
import 'provider_hub.dart';

/// Custom scheme a game (or the backend's return page) can navigate to in order to close itself: `kinggames://close`.
const kCloseUrl = 'kinggames://close';

/// Whether the WebView may load [target] for a game launched from [launch]. Only http(s) on the launch host, its subdomains or an
/// explicitly allowed host is accepted, so a game page cannot send the player to an arbitrary site inside the app.
bool isAllowedNavigation(Uri target, Uri launch, {Set<String> extraHosts = const {}}) {
  if (target.scheme == 'about' || target.scheme == 'data' || target.scheme == 'blob') return true;
  if (target.scheme != 'https' && target.scheme != 'http') return false;
  if (launch.scheme == 'https' && target.scheme != 'https') return false;
  final h = target.host.toLowerCase();
  bool matches(String host) => h == host.toLowerCase() || h.endsWith('.${host.toLowerCase()}');
  return matches(launch.host) || extraHosts.any(matches);
}

/// What the page inside the WebView can tell the app.
class ProviderWebViewHost {
  const ProviderWebViewHost({required this.onLoading, required this.onError, required this.onClose, required this.allow});
  final void Function(bool loading) onLoading;
  final void Function(String message) onError;
  final VoidCallback onClose;
  final bool Function(Uri) allow;
}

/// Builds the web view. The default is a real WebView; tests pass a fake.
typedef ProviderWebViewBuilder = Widget Function(BuildContext context, Uri url, ProviderWebViewHost host);

/// Launches [game] through [provider] and shows it: in a WebView for a real provider, or as the built-in game for the mock.
class ProviderGameScreen extends StatefulWidget {
  const ProviderGameScreen({super.key, required this.game, required this.provider, this.lang = 'en', this.webViewBuilder = defaultWebViewBuilder});
  final Game game;
  final GameProvider provider;
  final String lang;
  final ProviderWebViewBuilder webViewBuilder;

  @override
  State<ProviderGameScreen> createState() => _ProviderGameScreenState();
}

class _ProviderGameScreenState extends State<ProviderGameScreen> {
  LaunchResult? _launch;
  ProviderException? _error;
  bool _pageLoading = true;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _launch = null;
      _error = null;
      _pageLoading = true;
    });
    try {
      final r = await widget.provider.launch(widget.game.id, lang: widget.lang, returnUrl: kCloseUrl);
      if (!mounted) return;
      if (r.landscape) {
        SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
      setState(() => _launch = r);
    } on ProviderException catch (e) {
      if (!mounted) return;
      if (e.error == ProviderError.unauthorized) {
        // The session ended (the app has already signed the player out): leave the game so the login screen shows.
        Navigator.of(context).maybePop();
        return;
      }
      setState(() => _error = e);
    } catch (e) {
      if (mounted) setState(() => _error = ProviderException(ProviderError.unknown, '$e'));
    }
  }

  @override
  void dispose() {
    if (_launch?.landscape ?? false) {
      SystemChrome.setPreferredOrientations(const []);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    GameProviderHub.refreshBalance();
    Navigator.of(context).maybePop();
  }

  String _message(BuildContext c) {
    switch (_error?.error) {
      case ProviderError.network:
        return c.tr('No connection. Check your internet and try again.', 'সংযোগ নেই। ইন্টারনেট দেখে আবার চেষ্টা করুন।');
      case ProviderError.unauthorized:
        return c.tr('Please sign in again.', 'আবার সাইন ইন করুন।');
      case ProviderError.maintenance:
        return c.tr('This game is under maintenance. Please try later.', 'গেমটি মেইনটেন্যান্সে আছে। পরে চেষ্টা করুন।');
      case ProviderError.insufficientFunds:
        return c.tr('Not enough balance to start this game.', 'গেম শুরু করতে পর্যাপ্ত ব্যালেন্স নেই।');
      case ProviderError.notFound:
        return c.tr('This game is not available.', 'গেমটি পাওয়া যাচ্ছে না।');
      default:
        return c.tr('Could not open the game.', 'গেমটি খোলা যায়নি।');
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _launch;
    if (r != null && r.kind == LaunchKind.internal) return playScreenFor(gameById(r.internalGameId!));
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(children: [
          if (r != null && r.url != null)
            Positioned.fill(
              child: widget.webViewBuilder(
                context,
                r.url!,
                ProviderWebViewHost(
                  onLoading: (v) {
                    if (mounted && v != _pageLoading) setState(() => _pageLoading = v);
                  },
                  onError: (m) {
                    if (mounted) setState(() => _error = ProviderException(ProviderError.network, m));
                  },
                  onClose: _close,
                  allow: (u) => isAllowedNavigation(u, r.url!, extraHosts: GameProviderHub.extraAllowedHosts),
                ),
              ),
            ),
          if (_error == null && (r == null || _pageLoading))
            const Positioned.fill(child: ColoredBox(color: Colors.black, child: Center(child: CircularProgressIndicator(key: ValueKey('provider_loading'), color: Color(0xFFFFC21A))))),
          if (_error != null)
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFF1A0B0D),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.cloud_off_rounded, color: Colors.white54, size: 56),
                      const SizedBox(height: 14),
                      Text(_message(context), key: const ValueKey('provider_error'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)),
                      const SizedBox(height: 18),
                      FilledButton(key: const ValueKey('provider_retry'), onPressed: _start, child: Text(context.tr('Try again', 'আবার চেষ্টা করুন'))),
                    ]),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 6,
            top: 6,
            child: IconButton(key: const ValueKey('provider_close'), onPressed: _close, style: IconButton.styleFrom(backgroundColor: Colors.black54), icon: const Icon(Icons.close_rounded, color: Colors.white)),
          ),
        ]),
      ),
    );
  }
}

/// The real thing: webview_flutter.
Widget defaultWebViewBuilder(BuildContext context, Uri url, ProviderWebViewHost host) => _NativeWebView(url: url, host: host);

class _NativeWebView extends StatefulWidget {
  const _NativeWebView({required this.url, required this.host});
  final Uri url;
  final ProviderWebViewHost host;
  @override
  State<_NativeWebView> createState() => _NativeWebViewState();
}

class _NativeWebViewState extends State<_NativeWebView> {
  late final WebViewController _c;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      // A page can call KingApp.postMessage('close') to leave the game.
      ..addJavaScriptChannel('KingApp', onMessageReceived: (m) {
        if (m.message == 'close') widget.host.onClose();
      })
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (req) {
          final u = Uri.tryParse(req.url);
          if (u == null) return NavigationDecision.prevent;
          if (req.url.startsWith(kCloseUrl)) {
            widget.host.onClose();
            return NavigationDecision.prevent;
          }
          return widget.host.allow(u) ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
        onPageStarted: (_) => widget.host.onLoading(true),
        onPageFinished: (_) => widget.host.onLoading(false),
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) widget.host.onError(e.description);
        },
      ))
      ..loadRequest(widget.url);
  }

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _c);
}
