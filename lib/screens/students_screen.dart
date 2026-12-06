import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../widgets/avatar.dart';
import 'student_sheet.dart';
import '../widgets/pressable.dart';

class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key, this.standalone = false, this.onlyClass});
  final bool standalone;
  final String? onlyClass;
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    return ListenableBuilder(
      listenable: Listenable.merge([lang, store]),
      builder: (context, _) {
        final _ = Theme.of(context);
        final t = lang.t;
        final all = store.active;
        final base = widget.onlyClass == null ? all : all.where((s) => s.className == widget.onlyClass).toList();
        final q = _q.trim().toLowerCase();
        final list = q.isEmpty ? base : base.where((s) => s.name.toLowerCase().contains(q) || '${s.roll}' == q).toList();
        return Scaffold(
          appBar: AppBar(title: Text(widget.onlyClass ?? t('All Students'))),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(border: InputBorder.none, icon: const Icon(Icons.search_rounded), hintText: t('Search students')),
                ),
              ),
            ),
            Expanded(
              child: store.loading
                  ? const Center(child: CircularProgressIndicator())
                  : store.error != null && base.isEmpty
                      ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Padding(padding: const EdgeInsets.all(24), child: Text(store.error!, textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis)), FilledButton(onPressed: store.load, child: Text(t('Retry')))]))
                      : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final s = list[i];
                  return RepaintBoundary(
                    child: Pressable(
                      onTap: () => showStudentProfile(context, s),
                      child: SoftCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(children: [
                          StudentAvatar(s),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                              Text('${s.className} · ${t('Roll')} ${s.roll}', style: TextStyle(fontSize: 12.5, color: T.mutedFg)),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]),
        );
      },
    );
  }
}
