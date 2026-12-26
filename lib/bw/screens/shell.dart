import 'package:material_ui/material_ui.dart';

import '../state.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'scores_screen.dart';

/// One live copy of every tab (IndexedStack), so tabs switch instantly and keep their scroll position. There is no bottom bar:
/// Home reaches Scores (trophy) and Profile (avatar) from its header, and both have a back arrow.
/// Home has its own Navigator: the Games screen is pushed inside it.
class BwShell extends StatefulWidget {
  const BwShell({super.key});
  @override
  State<BwShell> createState() => _BwShellState();
}

class _BwShellState extends State<BwShell> {
  final _homeNav = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: currentTab,
      builder: (context, tab, _) => PopScope(
        // Android back: first close a pushed screen on Home, then return to the Home tab, then leave the app.
        canPop: tab == 0 && !(_homeNav.currentState?.canPop() ?? false),
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (tab == 0) {
            _homeNav.currentState?.maybePop();
          } else {
            currentTab.value = 0;
          }
        },
        child: Scaffold(
          body: IndexedStack(index: tab, children: [
            Navigator(
              key: _homeNav,
              onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
            ),
            const ScoresScreen(),
            const ProfileScreen(),
          ]),
        ),
      ),
    );
  }
}
