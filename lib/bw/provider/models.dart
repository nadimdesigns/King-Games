// Plain data the app exchanges with its own backend about third-party (provider) games.
// Nothing here holds a provider key or secret: those live only on the backend.

enum ProviderCategory { slots, fishing, table, live, crash, other }

ProviderCategory categoryFromString(String? s) => ProviderCategory.values.firstWhere((c) => c.name == s, orElse: () => ProviderCategory.other);

class ProviderGame {
  const ProviderGame({required this.id, required this.name, this.category = ProviderCategory.other, this.thumbnail, this.provider = ''});

  /// Id the backend knows the game by (sent back unchanged to [GameProvider.launch]).
  final String id;
  final String name;
  final ProviderCategory category;

  /// Absolute image URL for the tile, if the backend supplies one.
  final String? thumbnail;

  /// Studio / provider label, for display only.
  final String provider;

  factory ProviderGame.fromJson(Map<String, dynamic> j) => ProviderGame(
        id: '${j['id']}',
        name: '${j['name'] ?? j['id']}',
        category: categoryFromString(j['category'] as String?),
        thumbnail: j['thumbnail'] as String?,
        provider: '${j['provider'] ?? ''}',
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'category': category.name, if (thumbnail != null) 'thumbnail': thumbnail, 'provider': provider};
}

/// How a launched game should be shown.
enum LaunchKind {
  /// Load [LaunchResult.url] in a WebView (what a real provider returns).
  web,

  /// Open the app's own built-in game with [LaunchResult.internalGameId] (what the mock returns).
  internal,
}

class LaunchResult {
  const LaunchResult.web({required Uri this.url, this.sessionId = '', this.expiresAt, this.landscape = false})
      : kind = LaunchKind.web,
        internalGameId = null;
  const LaunchResult.internal(String this.internalGameId)
      : kind = LaunchKind.internal,
        url = null,
        sessionId = '',
        expiresAt = null,
        landscape = false;

  final LaunchKind kind;
  final Uri? url;
  final String? internalGameId;
  final String sessionId;

  /// Launch URLs are short-lived; after this the game must be launched again.
  final DateTime? expiresAt;
  final bool landscape;

  bool get expired => expiresAt != null && DateTime.now().isAfter(expiresAt!);

  factory LaunchResult.fromJson(Map<String, dynamic> j) {
    final url = Uri.tryParse('${j['url'] ?? ''}');
    if (url == null || !(url.scheme == 'https' || url.scheme == 'http') || url.host.isEmpty) {
      throw const ProviderException(ProviderError.badResponse, 'The server did not return a valid game URL.');
    }
    return LaunchResult.web(
      url: url,
      sessionId: '${j['sessionId'] ?? ''}',
      expiresAt: j['expiresAt'] == null ? null : DateTime.tryParse('${j['expiresAt']}'),
      landscape: j['orientation'] == 'landscape',
    );
  }
}

class WalletBalance {
  const WalletBalance(this.amount, this.currency);
  final double amount;
  final String currency;
  factory WalletBalance.fromJson(Map<String, dynamic> j) => WalletBalance((j['balance'] as num?)?.toDouble() ?? 0, '${j['currency'] ?? ''}');
}

enum ProviderError { network, unauthorized, maintenance, insufficientFunds, notFound, badResponse, unknown }

class ProviderException implements Exception {
  const ProviderException(this.error, [this.message = '']);
  final ProviderError error;
  final String message;
  @override
  String toString() => 'ProviderException(${error.name}${message.isEmpty ? '' : ': $message'})';
}
