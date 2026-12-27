import 'package:material_ui/material_ui.dart';

enum GameTag { popular, board, sports, arcade }

class Game {
  const Game({
    required this.id,
    required this.name,
    required this.nameBn,
    required this.colors,
    required this.tags,
    this.shortName,
  });

  /// Catalogue id; also picks the cover picture (`games/covers.dart`) and the download address of the game's own app (`downloads/game_apk.dart`).
  final String id;
  final String name;
  final String nameBn;

  /// Label used on the small home-screen tiles.
  final String? shortName;

  /// Tile gradient, top-left -> bottom-right.
  final List<Color> colors;
  final Set<GameTag> tags;

  String get label => shortName ?? name;
}

/// The catalogue: free classic games, all of them playable offline.
const List<Game> kGames = [
  Game(id: 'carrom', name: 'Carrom', nameBn: 'ক্যারম', colors: [Color(0xFFF59E0B), Color(0xFF7C2D12)], tags: {GameTag.popular, GameTag.board}),
  Game(id: 'chess', name: 'Chess', nameBn: 'দাবা', colors: [Color(0xFF6366F1), Color(0xFF1E1B4B)], tags: {GameTag.popular, GameTag.board}),
  Game(id: 'cricket', name: 'Indoor Cricket', nameBn: 'ইনডোর ক্রিকেট', shortName: 'Cricket', colors: [Color(0xFF38BDF8), Color(0xFF1E3A8A)], tags: {GameTag.popular, GameTag.sports}),
  Game(id: 'penalty', name: 'Penalty Kicks', nameBn: 'পেনাল্টি কিক', shortName: 'Penalty', colors: [Color(0xFF22C55E), Color(0xFF14532D)], tags: {GameTag.popular, GameTag.sports}),
  Game(id: 'billiard', name: 'Billiard', nameBn: 'বিলিয়ার্ড', colors: [Color(0xFF10B981), Color(0xFF064E3B)], tags: {GameTag.popular, GameTag.sports}),
  Game(id: 'moto', name: 'Moto GP Rush', nameBn: 'মোটো জিপি রাশ', shortName: 'Moto GP', colors: [Color(0xFFEF4444), Color(0xFF7F1D1D)], tags: {GameTag.popular, GameTag.arcade}),
  Game(id: 'cards', name: 'Crazy Eights', nameBn: 'ক্রেজি এইটস', shortName: 'Cards', colors: [Color(0xFF8B5CF6), Color(0xFF3B0764)], tags: {GameTag.board}),
  Game(id: 'marriage29', name: 'Marriage 29', nameBn: 'ম্যারেজ ২৯', shortName: '29 Cards', colors: [Color(0xFFEC4899), Color(0xFF831843)], tags: {GameTag.popular, GameTag.board}),
  Game(id: 'archery', name: 'Archery', nameBn: 'তীরন্দাজি', colors: [Color(0xFFFACC15), Color(0xFF854D0E)], tags: {GameTag.popular, GameTag.sports}),
  Game(id: 'bounce', name: 'Bounce Ball', nameBn: 'বাউন্স বল', colors: [Color(0xFFFB7185), Color(0xFF881337)], tags: {GameTag.popular, GameTag.arcade}),
];

Game gameById(String id) => kGames.firstWhere((g) => g.id == id);
