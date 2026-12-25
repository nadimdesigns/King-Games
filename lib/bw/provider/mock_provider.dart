import '../data/games.dart';
import 'game_provider.dart';
import 'models.dart';

/// Offline stand-in: lists the catalogue and "launches" each game as the app's own free-to-play version.
/// Use it until a real backend and provider credentials exist.
class MockGameProvider implements GameProvider {
  MockGameProvider({this.latency = const Duration(milliseconds: 350)});
  final Duration latency;

  @override
  Future<List<ProviderGame>> listGames() async {
    await Future<void>.delayed(latency);
    return [
      for (final g in kGames)
        ProviderGame(
          id: g.id,
          name: g.name,
          category: g.tags.contains(GameTag.fishing) ? ProviderCategory.fishing : (g.tags.contains(GameTag.slots) ? ProviderCategory.slots : ProviderCategory.table),
          provider: 'mock',
        ),
    ];
  }

  @override
  Future<LaunchResult> launch(String gameId, {String lang = 'en', String? returnUrl}) async {
    await Future<void>.delayed(latency);
    if (!kGames.any((g) => g.id == gameId)) throw const ProviderException(ProviderError.notFound, 'Unknown game');
    return LaunchResult.internal(gameId);
  }

  @override
  Future<WalletBalance> balance() async => const WalletBalance(0, 'PLAY');
}
