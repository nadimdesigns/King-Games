import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../widgets/pressable.dart';
import 'attendance_screen.dart';
import 'classes_screen.dart';
import 'notifications_screen.dart';
import 'recycle_bin_screen.dart';
import 'students_screen.dart';
import 'simple_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    final t = lang.t;
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    final tiles = <_Tile>[
      _Tile('All Classes', Icons.menu_book_rounded, null, () => open(const ClassesScreen(standalone: true))),
      _Tile('All Students', Icons.groups_rounded, T.success, () => open(const StudentsScreen(standalone: true))),
      _Tile('Attendance', Icons.fact_check_rounded, null, () => open(const AttendanceScreen())),
      _Tile('Fee Collection', Icons.payments_rounded, null, () => open(const SimpleScreen(title: 'Fee Collection', icon: Icons.payments_rounded))),
      _Tile('Exam Routine', Icons.event_note_rounded, null, () => open(const SimpleScreen(title: 'Exam Routine', icon: Icons.event_note_rounded))),
      _Tile('Exam Result', Icons.emoji_events_rounded, null, () => open(const SimpleScreen(title: 'Exam Result', icon: Icons.emoji_events_rounded))),
      _Tile('Class Routine', Icons.schedule_rounded, null, () => open(const SimpleScreen(title: 'Class Routine', icon: Icons.schedule_rounded))),
      _Tile('Notice Board', Icons.campaign_rounded, null, () => open(const NotificationsScreen())),
      _Tile('Recycle Bin', Icons.delete_outline_rounded, T.destructive, () => open(const RecycleBinScreen())),
      _Tile('Subjects', Icons.category_rounded, null, () => open(const SimpleScreen(title: 'Subjects', icon: Icons.category_rounded))),
    ];
    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('Welcome back'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: T.mutedFg)),
                    const SizedBox(height: 2),
                    Text(t('ShikkhaLoy'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  ]),
                ),
                Pressable(
                  onTap: () => open(const NotificationsScreen()),
                  child: const SoftCircle(child: Icon(Icons.notifications_none_rounded)),
                ),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            sliver: SliverToBoxAdapter(
              child: Row(children: [
                Expanded(child: _Stat(label: t('Collected this month'), value: '৳ 1,84,500', kind: CardKind.revenue)),
                const SizedBox(width: 12),
                Expanded(child: _Stat(label: t('Due'), value: '৳ 36,200', kind: CardKind.expense)),
              ]),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1),
              itemCount: tiles.length,
              itemBuilder: (context, i) => RepaintBoundary(child: tiles[i].build(t)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile {
  const _Tile(this.label, this.icon, _, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  Widget build(String Function(String) t) => Pressable(
        onTap: onTap,
        child: SoftCard(
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: T.accent, shape: BoxShape.circle),
              child: Icon(icon, color: T.primary, size: 26),
            ),
            const SizedBox(height: 8),
            Text(t(label), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.15)),
          ]),
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.kind});
  final String label;
  final String value;
  final CardKind kind;
  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    final fg = kind == CardKind.revenue ? T.revenueText : T.expenseText;
    return SoftCard(
      kind: kind,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg)),
        const SizedBox(height: 4),
        Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: fg)),
      ]),
    );
  }
}

class SoftCircle extends StatelessWidget {
  const SoftCircle({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: T.card, shape: BoxShape.circle, border: Border.all(color: T.border)),
      child: child,
    );
  }
}
