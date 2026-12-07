import 'package:material_ui/material_ui.dart';

enum GameArtKind { crown, slots, roulette, cards, emoji }

enum GameTag { popular, slots, casino, live, fishing }

class Game {
  const Game({
    required this.id,
    required this.name,
    required this.kind,
    required this.colors,
    required this.tags,
    this.shortName,
    this.emoji,
    this.asset,
  });

  final String id;
  final String name;

  /// Label used on the small home-screen tiles ("Fortune Gems" for "Fortune Gems 3").
  final String? shortName;
  final GameArtKind kind;
  final String? emoji;

  /// Cover image. When set it replaces the artwork drawn in code, and the title is part of the picture (so none is drawn on top).
  final String? asset;

  /// Tile gradient, top-left -> bottom-right.
  final List<Color> colors;
  final Set<GameTag> tags;

  String get label => shortName ?? name;
}

/// The catalogue, in the order of the mock-up's Home grid first. Pure sample data.
const List<Game> kGames = [
  Game(id: 'super_ace', asset: 'assets/bw/game_super_ace.png', name: 'Super Ace', kind: GameArtKind.crown, colors: [Color(0xFF7C3AED), Color(0xFF1E1B8F)], tags: {GameTag.popular, GameTag.slots, GameTag.casino}),
  Game(id: 'mahjong_ways_2', asset: 'assets/bw/game_mahjong_ways_2.png', name: 'Mahjong Ways 2', kind: GameArtKind.emoji, emoji: '🀄', colors: [Color(0xFF22C55E), Color(0xFF0B6B3A)], tags: {GameTag.popular, GameTag.slots, GameTag.casino}),
  Game(id: 'fortune_gems', asset: 'assets/bw/game_fortune_gems.png', name: 'Fortune Gems 3', shortName: 'Fortune Gems', kind: GameArtKind.emoji, emoji: '💎', colors: [Color(0xFFF97316), Color(0xFF9A1B1B)], tags: {GameTag.popular, GameTag.slots, GameTag.casino}),
  Game(id: 'dragon_fishing', asset: 'assets/bw/game_dragon_fishing.png', name: 'Dragon Fishing', kind: GameArtKind.emoji, emoji: '🐉', colors: [Color(0xFFFB923C), Color(0xFF0E5FB5)], tags: {GameTag.popular, GameTag.fishing}),
  Game(id: 'slots_777', asset: 'assets/bw/game_slots_777.png', name: '777 Slots', kind: GameArtKind.slots, colors: [Color(0xFFFF7A1A), Color(0xFFB4121B)], tags: {GameTag.popular, GameTag.slots, GameTag.casino}),
  Game(id: 'fishing_world', asset: 'assets/bw/game_fishing_world.png', name: 'Fishing World', kind: GameArtKind.emoji, emoji: '🦈', colors: [Color(0xFF38BDF8), Color(0xFF0B4FA8)], tags: {GameTag.popular, GameTag.fishing}),
  Game(id: 'roulette', asset: 'assets/bw/game_roulette.png', name: 'Roulette', kind: GameArtKind.roulette, colors: [Color(0xFFDC2626), Color(0xFF6B1010)], tags: {GameTag.popular, GameTag.casino, GameTag.live}),
  Game(id: 'poker', asset: 'assets/bw/game_poker.png', name: 'Poker', kind: GameArtKind.cards, colors: [Color(0xFF3B5BFF), Color(0xFF14246B)], tags: {GameTag.popular, GameTag.casino, GameTag.live}),
  Game(id: 'money_coming', name: 'Money Coming', kind: GameArtKind.emoji, emoji: '🀄', colors: [Color(0xFF16A34A), Color(0xFF14532D)], tags: {GameTag.slots, GameTag.casino}),
  Game(id: 'golden_empire', name: 'Golden Empire', kind: GameArtKind.emoji, emoji: '🏯', colors: [Color(0xFFF59E0B), Color(0xFF7C1D1D)], tags: {GameTag.slots, GameTag.casino}),
  Game(id: 'mega_ace', name: 'Mega Ace', kind: GameArtKind.crown, colors: [Color(0xFFEF4444), Color(0xFF7F1D1D)], tags: {GameTag.slots, GameTag.casino}),
  Game(id: 'fishing_panda', name: 'Fishing Panda', kind: GameArtKind.emoji, emoji: '🐼', colors: [Color(0xFF22D3EE), Color(0xFF1D4ED8)], tags: {GameTag.fishing}),
];

/// The two orders the Games screen shows ("All" = main grid, then the Fishing section), exactly as in the mock-up.
const List<String> kGamesGridOrder = ['super_ace', 'fortune_gems', 'dragon_fishing', 'money_coming', 'golden_empire', 'mega_ace'];
const List<String> kFishingOrder = ['fishing_world', 'fishing_panda'];

Game gameById(String id) => kGames.firstWhere((g) => g.id == id);
