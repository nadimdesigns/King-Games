import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../data.dart';
import '../widgets/pressable.dart';
import 'students_screen.dart';

class ClassesScreen extends StatelessWidget {
  const ClassesScreen({super.key, this.standalone = false});
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    final t = lang.t;
    final list = ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: classes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final c = classes[i];
        return RepaintBoundary(
          child: Pressable(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentsScreen(standalone: true, onlyClass: c.name))),
            child: SoftCard(
              child: Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: T.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                  alignment: Alignment.center,
                  child: Text('${i + 1}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: T.primary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(lang.bn ? c.nameBn : c.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('${c.students} ${t('students')} · ${c.teacher}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: T.mutedFg)),
                  ]),
                ),
                Icon(Icons.chevron_right_rounded, color: T.mutedFg),
              ]),
            ),
          ),
        );
      },
    );
    return ListenableBuilder(
      listenable: lang,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: Text(t('All Classes'))),
        body: list,
      ),
    );
  }
}
