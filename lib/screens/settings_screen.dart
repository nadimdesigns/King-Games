import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../widgets/pressable.dart';
import 'recycle_bin_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    return ListenableBuilder(
      listenable: Listenable.merge([lang, themeMode, store]),
      builder: (context, _) {
        final _ = Theme.of(context);
        final t = lang.t;
        final dark = themeMode.value == ThemeMode.dark;
        return SafeArea(
          bottom: false,
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 24), children: [
            Padding(padding: const EdgeInsets.fromLTRB(2, 0, 2, 12), child: Text(t('Settings'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
            SoftCard(
              child: Row(children: [
                const Icon(Icons.dark_mode_rounded),
                const SizedBox(width: 12),
                Expanded(child: Text(t('Dark mode'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
                Switch(value: dark, onChanged: (v) => themeMode.value = v ? ThemeMode.dark : ThemeMode.light),
              ]),
            ),
            const SizedBox(height: 10),
            Pressable(
              onTap: lang.toggle,
              child: SoftCard(
                child: Row(children: [
                  const Icon(Icons.translate_rounded),
                  const SizedBox(width: 12),
                  Expanded(child: Text(t('Language'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
                  Text(lang.bn ? 'বাংলা' : 'English', style: TextStyle(fontWeight: FontWeight.w800, color: T.primary)),
                ]),
              ),
            ),
            const SizedBox(height: 10),
            Pressable(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecycleBinScreen())),
              child: SoftCard(
                child: Row(children: [
                  const Icon(Icons.delete_outline_rounded),
                  const SizedBox(width: 12),
                  Expanded(child: Text(t('Recycle Bin'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
                  Text('${store.trash.length}', style: TextStyle(fontWeight: FontWeight.w800, color: T.destructive)),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            SoftCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Smooth UI preview'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(t('No database, no internet: every screen runs on sample data.'), style: TextStyle(fontSize: 13.5, height: 1.35, color: T.mutedFg)),
              ]),
            ),
          ]),
        );
      },
    );
  }
}
