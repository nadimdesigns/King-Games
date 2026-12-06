import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import 'classes_screen.dart';
import 'home_screen.dart';
import 'settings_screen.dart';
import 'students_screen.dart';

/// Bottom bar + one live copy of every tab (IndexedStack): switching a tab is instant and keeps its scroll position.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    final t = lang.t;
    return Scaffold(
      body: IndexedStack(index: _i, children: const [HomeScreen(), ClassesScreen(), StudentsScreen(), SettingsScreen()]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (v) {
          HapticFeedback.selectionClick();
          setState(() => _i = v);
        },
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home_rounded), label: t('Home')),
          NavigationDestination(icon: const Icon(Icons.menu_book_outlined), selectedIcon: const Icon(Icons.menu_book_rounded), label: t('Classes')),
          NavigationDestination(icon: const Icon(Icons.groups_outlined), selectedIcon: const Icon(Icons.groups_rounded), label: t('Students')),
          NavigationDestination(icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings_rounded), label: t('Settings')),
        ],
      ),
    );
  }
}
