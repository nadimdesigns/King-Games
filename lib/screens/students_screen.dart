import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data.dart';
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
    return ListenableBuilder(
      listenable: lang,
      builder: (context, _) {
        final t = lang.t;
        final base = widget.onlyClass == null ? students : students.where((s) => s.className == widget.onlyClass).toList();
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
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final s = list[i];
                  return RepaintBoundary(
                    child: Pressable(
                      onTap: () => showStudentSheet(context, s),
                      child: SoftCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: Colors.primaries[s.id % Colors.primaries.length].withValues(alpha: 0.18),
                            child: Text(s.name[0], style: TextStyle(fontWeight: FontWeight.w800, color: Colors.primaries[s.id % Colors.primaries.length].shade700)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                              Text('${s.className} · ${t('Roll')} ${s.roll}', style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B))),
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

/// iOS-style sheet (opens from the bottom here because it is a preview of the NEW design, not of the old rule set).
void showStudentSheet(BuildContext context, Student s) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(radius: 34, child: Text(s.name[0], style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800))),
        const SizedBox(height: 12),
        Text(s.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        Text('${s.className} · ${lang.t('Roll')} ${s.roll}', style: const TextStyle(color: Color(0xFF64748B))),
      ]),
    ),
  );
}
