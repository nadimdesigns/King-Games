import 'package:material_ui/material_ui.dart';

import '../state.dart';
import '../widgets/bottom_nav.dart';
import 'guest_bar.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'promotion_screen.dart';
import 'rewards_screen.dart';
import 'wallet_screen.dart';

/// Bottom bar + one live copy of every tab (IndexedStack), so tabs switch instantly and keep their scroll position.
/// Home has its own Navigator: the Games screen is pushed inside it, so the bottom bar stays visible (as in the mock-up).
class BwShell extends StatefulWidget {
  const BwShell({super.key});
  @override
  State<BwShell> createState() => _BwShellState();
}

class _BwShellState extends State<BwShell> {
  final _homeNav = GlobalKey<NavigatorState>();

  void _select(int i) {
    if (i == currentTab.value && i == 0) {
      _homeNav.currentState?.popUntil((r) => r.isFirst); // tapping Home again returns to the lobby
    }
    currentTab.value = i;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([currentTab, auth]),
      builder: (context, _) {
        final member = auth.signedIn;
        final tab = member ? currentTab.value : 0; // guests only have the lobby
        return PopScope(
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
            // Account tabs exist only for signed-in players, so a guest never sees (or builds) wallet and profile data.
            if (member) ...const [PromotionScreen(), WalletScreen(), RewardsScreen(), ProfileScreen()] else ...const [SizedBox.shrink(), SizedBox.shrink(), SizedBox.shrink(), SizedBox.shrink()],
          ]),
          bottomNavigationBar: member ? BwBottomNav(index: tab, onTap: _select) : const GuestBar(),
        ),
      );
      },
    );
  }
}
