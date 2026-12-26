import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'games/play_kit.dart';
import 'store.dart';

/// App-wide state as plain notifiers (no state-management package, like the rest of this repo).

/// Light / dark. Starts on the phone's own setting.
final ValueNotifier<ThemeMode> bwThemeMode = ValueNotifier(ThemeMode.system);

/// Which bottom-bar tab is showing: 0 Home, 1 Scores, 2 Profile.
final ValueNotifier<int> currentTab = ValueNotifier(0);

/// The player on this phone: a name and how many games they have finished. There are no accounts and nothing is sent anywhere.
class PlayerProfile extends ChangeNotifier {
  static const defaultName = 'Player';
  String name = defaultName;
  int played = 0;

  void rename(String v) {
    final t = v.trim();
    name = t.isEmpty ? defaultName : (t.length > 20 ? t.substring(0, 20) : t);
    notifyListeners();
    save();
  }

  void countGame() {
    played++;
    notifyListeners();
    save();
  }

  /// Forget the scores and the games-played counter (the name stays).
  void resetScores() {
    played = 0;
    BestScores.reset();
    notifyListeners();
    save();
  }

  bool _wired = false;

  void _onBest() {
    notifyListeners();
    save();
  }

  /// Load the saved profile, then keep it saved: every finished game counts and every new best score is stored.
  Future<void> init() async {
    await load();
    if (_wired) return;
    _wired = true;
    BestScores.finished.addListener(countGame);
    BestScores.notifier.addListener(_onBest);
  }

  @visibleForTesting
  void unwire() {
    if (!_wired) return;
    _wired = false;
    BestScores.finished.removeListener(countGame);
    BestScores.notifier.removeListener(_onBest);
  }

  Future<void> save() => kv.write('king_profile', jsonEncode({'name': name, 'played': played, 'best': BestScores.notifier.value}));

  Future<void> load() async {
    try {
      final raw = await kv.read('king_profile');
      if (raw == null) return;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      name = (m['name'] as String?)?.trim().isNotEmpty == true ? m['name'] as String : defaultName;
      played = (m['played'] as num?)?.toInt() ?? 0;
      final best = m['best'];
      if (best is Map) BestScores.notifier.value = {for (final e in best.entries) '${e.key}': (e.value as num).toInt()};
      notifyListeners();
    } catch (_) {
      // a damaged save is ignored: the player starts fresh
    }
  }
}

final PlayerProfile profile = PlayerProfile();

/// Ids of the games the player hearted (long-press a tile).
final ValueNotifier<Set<String>> favorites = ValueNotifier(<String>{});

void toggleFavorite(String id) {
  final next = {...favorites.value};
  next.contains(id) ? next.remove(id) : next.add(id);
  favorites.value = next;
}
