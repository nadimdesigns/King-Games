import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../i18n.dart';
import '../theme/palette.dart';
import '../updates/patch_service.dart';

/// "Patch 2 · pull down on Home to update": which over-the-air patch is running. Hidden in builds that have no updater.
class PatchLabel extends StatefulWidget {
  const PatchLabel({super.key, this.color, this.pullHint = true});
  final Color? color;

  /// The hub says "pull down on Home"; the single-game apps check for updates on their own and just show the number.
  final bool pullHint;
  @override
  State<PatchLabel> createState() => _PatchLabelState();
}

class _PatchLabelState extends State<PatchLabel> {
  @override
  void initState() {
    super.initState();
    patchService.addListener(_changed);
    if (!patchService.loaded) unawaited(patchService.load());
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    patchService.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!patchService.loaded || !patchService.available) return const SizedBox.shrink();
    final n = patchService.currentPatch;
    final text = !widget.pullHint
        ? (n == null ? '' : context.tr('Patch $n', 'প্যাচ $n'))
        : n == null
        ? context.tr('No patch yet · pull down on Home to check for updates', 'এখনও কোনো প্যাচ নেই · আপডেট দেখতে হোমে নিচে টানুন')
        : context.tr('Patch $n · pull down on Home to check for updates', 'প্যাচ $n · আপডেট দেখতে হোমে নিচে টানুন');
    return Text(text, key: const ValueKey('patch_note'), textAlign: TextAlign.center, style: TextStyle(color: widget.color ?? BwPalette.darkTheme.textDim.withValues(alpha: .75), fontSize: 10));
  }
}
