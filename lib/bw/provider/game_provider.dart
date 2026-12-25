import 'models.dart';

/// What the app needs from a game provider. The app never talks to a provider directly: an implementation either talks to the
/// app's own backend ([HttpGameProvider]) or fakes it for development ([MockGameProvider]).
abstract class GameProvider {
  /// Games the player may open.
  Future<List<ProviderGame>> listGames();

  /// Ask for a session of [gameId]. [returnUrl] is where the game sends the player when they exit.
  Future<LaunchResult> launch(String gameId, {String lang = 'en', String? returnUrl});

  /// The player's real wallet at the operator (the provider only ever sees it through the backend).
  Future<WalletBalance> balance();
}
