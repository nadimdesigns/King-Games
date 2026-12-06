import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data.dart';
import '../widgets/pressable.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: lang,
      builder: (context, _) {
        final t = lang.t;
        final today = notices.where((n) => n.today).toList();
        final older = notices.where((n) => !n.today).toList();
        Widget group(String title, List<AppNotice> items) => SliverMainAxisGroup(slivers: [
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 8), child: Text(t(title), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF64748B))))),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final n = items[i];
                    return RepaintBoundary(
                      child: Pressable(
                        onTap: () {},
                        child: SoftCard(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(n.title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800))),
                              Text(n.when, style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
                            ]),
                            const SizedBox(height: 4),
                            Text(n.body, style: const TextStyle(fontSize: 13.5, height: 1.35, color: Color(0xFF64748B))),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ]);
        return Scaffold(
          appBar: AppBar(title: Text(t('Notifications'))),
          body: CustomScrollView(slivers: [group('Today', today), group('Earlier', older), const SliverToBoxAdapter(child: SizedBox(height: 24))]),
        );
      },
    );
  }
}
