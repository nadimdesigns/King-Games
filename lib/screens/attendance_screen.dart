import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../student.dart';
import '../widgets/pressable.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});
  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  late final List<Student> _list = store.active.where((s) => s.className == 'Class 6').toList();
  final Set<String> _absent = {};

  @override
  Widget build(BuildContext context) {
    final t = lang.t;
    return ListenableBuilder(
      listenable: lang,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(t('Attendance')),
          actions: [
            TextButton(onPressed: () => setState(_absent.clear), child: Text(t('Mark all present'))),
          ],
        ),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          itemCount: _list.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final s = _list[i];
            final absent = _absent.contains(s.id);
            return RepaintBoundary(
              child: Pressable(
                haptic: false,
                onTap: () {
                  HapticFeedback.lightImpact();
                  setState(() => absent ? _absent.remove(s.id) : _absent.add(s.id));
                },
                child: SoftCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    SizedBox(width: 30, child: Text('${s.roll}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF64748B)))),
                    Expanded(child: Text(s.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: absent ? const Color(0xFFFFE4E6) : const Color(0xFFDCFCE7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(absent ? t('Absent') : t('Present'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: absent ? const Color(0xFFBE123C) : const Color(0xFF15803D))),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            HapticFeedback.mediumImpact();
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Saved')), duration: const Duration(seconds: 1)));
          },
          icon: const Icon(Icons.check_rounded),
          label: Text(t('Save')),
        ),
      ),
    );
  }
}
