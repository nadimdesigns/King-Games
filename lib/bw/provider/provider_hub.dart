import 'package:flutter/foundation.dart';

import 'auth_service.dart';
import 'game_provider.dart';
import 'models.dart';
import '../referral/referral_service.dart';
import '../state.dart';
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

  /// Called when the backend says the token is no longer valid (HTTP 401): the app signs the player out. Set by `AuthState`.
  static VoidCallback? onUnauthorized;

  /// True when a real backend is configured, so sign-in must go through it instead of the offline demo.
  static bool get requiresServerLogin => _authOverride == null ? (configuredUrl.isNotEmpty && configuredUrl != 'mock') : true;

  static AuthService? _authOverride;
  static AuthService? _authCached;
  static TokenStore? _storeOverride;
  static TokenStore? _storeCached;

  static AuthService get authService => _authOverride ?? (_authCached ??= requiresServerLogin ? HttpAuthService(baseUrl: configuredUrl) : const LocalAuthService());
  static TokenStore get tokenStore => _storeOverride ?? (_storeCached ??= requiresServerLogin ? SecureTokenStore() : MemoryTokenStore());

  static ReferralService? _referralOverride;
  static ReferralService? _referralCached;

  /// The backend's referral and deposit endpoints when a backend is configured, otherwise an offline demo.
  static ReferralService get referralService => _referralOverride ?? (_referralCached ??= (configuredUrl.isNotEmpty && configuredUrl != 'mock') ? HttpReferralService(baseUrl: configuredUrl, tokenProvider: () => sessionToken, onUnauthorized: () => onUnauthorized?.call()) : DemoReferralService(codeProvider: () => auth.referralCode));

  static GameProvider? _override;
  static GameProvider? _cached;

  /// Hosts the WebView may load besides the launch URL's own host (a provider's CDN, for example).
  static final Set<String> extraAllowedHosts = {};

  /// The ids that are served by the provider. Null means every game.
  static Set<String>? providerGameIds;

  static GameProvider? get provider {
    if (_override != null) return _override;
    if (configuredUrl.isEmpty) return null;
    return _cached ??= configuredUrl == 'mock' ? MockGameProvider() : HttpGameProvider(baseUrl: configuredUrl, tokenProvider: () => sessionToken, onUnauthorized: () => onUnauthorized?.call());
  }

  /// Base URL of the staff API. Set `--dart-define=GAME_ADMIN_URL=...` or leave it out to use `<origin of GAME_API_URL>/admin/api`.
  /// Empty when no backend is configured: the in-app admin panel then runs on offline demo data.
  static String get adminBaseUrl {
    const explicit = String.fromEnvironment('GAME_ADMIN_URL');
    if (explicit.isNotEmpty) return explicit;
    final u = Uri.tryParse(configuredUrl);
    if (u == null || !(u.scheme == 'http' || u.scheme == 'https') || u.host.isEmpty) return '';
    return '${u.origin}/admin/api';
  }

  static bool get enabled => provider != null;

  static bool serves(String gameId) => enabled && (providerGameIds == null || providerGameIds!.contains(gameId));

  @visibleForTesting
  static void debugSet(GameProvider? p, {Set<String>? ids}) {
    _override = p;
    providerGameIds = ids;
  }

  @visibleForTesting
  static void debugSetReferral(ReferralService? service) => _referralOverride = service;

  @visibleForTesting
  static void debugSetAuth({AuthService? service, TokenStore? store}) {
    _authOverride = service;
    _storeOverride = store;
  }
}
