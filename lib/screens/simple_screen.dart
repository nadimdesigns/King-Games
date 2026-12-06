import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../widgets/pressable.dart';

/// A placeholder page for the screens that are not part of this smoothness preview (only the slide-in matters).
class SimpleScreen extends StatelessWidget {
  const SimpleScreen({super.key, required this.title, required this.icon});
  final String title;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    return ListenableBuilder(
      listenable: lang,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(lang.t(title))),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (var i = 1; i <= 12; i++) ...[
              Pressable(
                onTap: () {},
                child: SoftCard(
                  child: Row(children: [
                    Icon(icon, color: T.primary),
                    const SizedBox(width: 12),
                    Expanded(child: Text('${lang.t(title)} · $i', style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
                  ]),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
