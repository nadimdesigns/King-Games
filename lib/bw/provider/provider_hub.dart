import 'package:flutter/foundation.dart';

import 'game_provider.dart';
import 'models.dart';
import 'http_provider.dart';
import 'mock_provider.dart';

/// Where the app gets its [GameProvider] from.
///
/// Off by default: the Games screen opens the built-in free-to-play games. Turn it on at build time, for example
///   flutter run --dart-define=GAME_API_URL=https://api.example.com/v1
/// (use `--dart-define=GAME_API_URL=mock` for the offline mock). Only the URL of YOUR backend goes into the app, never a provider key.
class GameProviderHub {
  GameProviderHub._();

  static const String configuredUrl = String.fromEnvironment('GAME_API_URL');

  /// The player's session token for your backend; set it after login.
  static String? sessionToken;

  /// The player's real balance at the operator, refreshed when a provider game closes. Null until known.
  static final ValueNotifier<WalletBalance?> balance = ValueNotifier(null);

  static Future<void> refreshBalance() async {
    final p = provider;
    if (p == null) return;
    try {
      balance.value = await p.balance();
    } catch (_) {
      // best effort: keep the last known balance
    }
  }

  static GameProvider? _override;
  static GameProvider? _cached;

  /// Hosts the WebView may load besides the launch URL's own host (a provider's CDN, for example).
  static final Set<String> extraAllowedHosts = {};

  /// The ids that are served by the provider. Null means every game.
  static Set<String>? providerGameIds;

  static GameProvider? get provider {
    if (_override != null) return _override;
    if (configuredUrl.isEmpty) return null;
    return _cached ??= configuredUrl == 'mock' ? MockGameProvider() : HttpGameProvider(baseUrl: configuredUrl, tokenProvider: () => sessionToken);
  }

  static bool get enabled => provider != null;

  static bool serves(String gameId) => enabled && (providerGameIds == null || providerGameIds!.contains(gameId));

  @visibleForTesting
  static void debugSet(GameProvider? p, {Set<String>? ids}) {
    _override = p;
    providerGameIds = ids;
  }
}
