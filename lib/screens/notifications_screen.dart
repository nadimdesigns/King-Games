import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../data.dart';
import '../widgets/pressable.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    return ListenableBuilder(
      listenable: lang,
      builder: (context, _) {
        final _ = Theme.of(context);
        final t = lang.t;
        final today = notices.where((n) => n.today).toList();
        final older = notices.where((n) => !n.today).toList();
        Widget group(String title, List<AppNotice> items) => SliverMainAxisGroup(slivers: [
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 8), child: Text(t(title), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: T.mutedFg)))),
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
                              Text(n.when, style: TextStyle(fontSize: 12, color: T.mutedFg)),
                            ]),
                            const SizedBox(height: 4),
                            Text(n.body, style: TextStyle(fontSize: 13.5, height: 1.35, color: T.mutedFg)),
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
