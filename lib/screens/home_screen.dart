import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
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
    final t = lang.t;
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    final tiles = <_Tile>[
      _Tile('All Classes', Icons.menu_book_rounded, const Color(0xFF2F6FED), () => open(const ClassesScreen(standalone: true))),
      _Tile('All Students', Icons.groups_rounded, const Color(0xFF16A34A), () => open(const StudentsScreen(standalone: true))),
      _Tile('Attendance', Icons.fact_check_rounded, const Color(0xFFEA7A1B), () => open(const AttendanceScreen())),
      _Tile('Fee Collection', Icons.payments_rounded, const Color(0xFF0E9F6E), () => open(const SimpleScreen(title: 'Fee Collection', icon: Icons.payments_rounded))),
      _Tile('Exam Routine', Icons.event_note_rounded, const Color(0xFF7C3AED), () => open(const SimpleScreen(title: 'Exam Routine', icon: Icons.event_note_rounded))),
      _Tile('Exam Result', Icons.emoji_events_rounded, const Color(0xFFDB2777), () => open(const SimpleScreen(title: 'Exam Result', icon: Icons.emoji_events_rounded))),
      _Tile('Class Routine', Icons.schedule_rounded, const Color(0xFF0891B2), () => open(const SimpleScreen(title: 'Class Routine', icon: Icons.schedule_rounded))),
      _Tile('Notice Board', Icons.campaign_rounded, const Color(0xFFD97706), () => open(const NotificationsScreen())),
      _Tile('Recycle Bin', Icons.delete_outline_rounded, const Color(0xFFDC2626), () => open(const RecycleBinScreen())),
      _Tile('Subjects', Icons.category_rounded, const Color(0xFF4F46E5), () => open(const SimpleScreen(title: 'Subjects', icon: Icons.category_rounded))),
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
                    Text(t('Welcome back'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF64748B))),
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
                Expanded(child: _Stat(label: t('Collected this month'), value: '৳ 1,84,500', color: const Color(0xFFDCFCE7), fg: const Color(0xFF15803D))),
                const SizedBox(width: 12),
                Expanded(child: _Stat(label: t('Due'), value: '৳ 36,200', color: const Color(0xFFFFE4E6), fg: const Color(0xFFBE123C))),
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
  const _Tile(this.label, this.icon, this.color, this.onTap);
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  Widget build(String Function(String) t) => Pressable(
        onTap: onTap,
        child: SoftCard(
          padding: const EdgeInsets.all(8),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 8),
            Text(t(label), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.15)),
          ]),
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color, required this.fg});
  final String label;
  final String value;
  final Color color;
  final Color fg;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SoftCard(
      tint: dark ? fg.withValues(alpha: 0.16) : color,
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: dark ? const Color(0x1FFFFFFF) : Colors.white, shape: BoxShape.circle),
      child: child,
    );
  }
}
