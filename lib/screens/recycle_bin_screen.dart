import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../tokens.dart';
import '../student.dart';
import '../widgets/avatar.dart';
import '../widgets/pressable.dart';

class RecycleBinScreen extends StatelessWidget {
  const RecycleBinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final _ = Theme.of(context); // rebuild when light/dark changes (colours come from tokens.dart)
    return ListenableBuilder(
      listenable: Listenable.merge([store, lang]),
      builder: (context, _) {
        final _ = Theme.of(context);
        final t = lang.t;
        final items = store.trash;
        return Scaffold(
          appBar: AppBar(title: Text(t('Recycle Bin'))),
          body: items.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.delete_outline_rounded, size: 56, color: T.mutedFg),
                    const SizedBox(height: 10),
                    Text(t('Recycle Bin is empty'), style: TextStyle(fontWeight: FontWeight.w700, color: T.mutedFg)),
                  ]),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final s = items[i];
                    return RepaintBoundary(
                      child: SoftCard(
                        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                        child: Row(children: [
                          StudentAvatar(s),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                              Text('${s.className} · ${t('Roll')} ${s.roll}', style: TextStyle(fontSize: 12.5, color: T.mutedFg)),
                            ]),
                          ),
                          IconButton(
                            tooltip: t('Restore'),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              store.restore(s);
                            },
                            icon: Icon(Icons.restore_rounded, color: T.success),
                          ),
                          IconButton(
                            tooltip: t('Delete permanently'),
                            onPressed: () => _confirmPurge(context, s),
                            icon: Icon(Icons.delete_forever_rounded, color: T.destructive),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
        );
      },
    );
  }
}

Future<void> _confirmPurge(BuildContext context, Student s) async {
  final t = lang.t;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(t('Delete permanently?')),
      content: Text('${s.name} ${t('and the photo will be removed for good. This cannot be undone.')}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('Cancel'))),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: FilledButton.styleFrom(backgroundColor: T.destructive),
          child: Text(t('Delete permanently')),
        ),
      ],
    ),
  );
  if (ok == true) {
    HapticFeedback.mediumImpact();
    await store.purge(s);
  }
}
