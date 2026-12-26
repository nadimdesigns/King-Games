import 'package:material_ui/material_ui.dart';

import '../games/play_kit.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'patch_label.dart';
import 'sheets.dart';

/// The player on this phone: name, a few numbers, settings. No account and no sign-in: everything stays on the phone.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _rename(BuildContext context) async {
    final p = context.bw;
    final c = TextEditingController(text: profile.name == PlayerProfile.defaultName ? '' : profile.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('rename_dialog'),
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.border)),
        title: Text(ctx.tr('Your name', 'আপনার নাম'), style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
        content: TextField(
          key: const ValueKey('rename_field'),
          controller: c,
          autofocus: true,
          maxLength: 20,
          style: TextStyle(color: p.text),
          decoration: InputDecoration(hintText: ctx.tr('Player name', 'প্লেয়ারের নাম'), hintStyle: TextStyle(color: p.textDim)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('Cancel', 'বাতিল'), style: TextStyle(color: p.textDim, fontWeight: FontWeight.w600))),
          TextButton(key: const ValueKey('rename_save'), onPressed: () => Navigator.pop(ctx, c.text), child: Text(ctx.tr('Save', 'সেভ'), style: TextStyle(color: p.goldText, fontWeight: FontWeight.w800))),
        ],
      ),
    );
    // (the controller is not disposed here: the dialog's TextField is still animating out and would use it)
    if (name != null) profile.rename(name);
  }

  Future<void> _confirmReset(BuildContext context) async {
    final p = context.bw;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('reset_dialog'),
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.border)),
        title: Text(ctx.tr('Reset all scores?', 'সব স্কোর মুছবেন?'), style: TextStyle(color: p.text, fontWeight: FontWeight.w800, fontSize: 18)),
        content: Text(ctx.tr('Your best scores and the games-played count go back to zero.', 'সেরা স্কোর ও খেলার সংখ্যা শূন্য হয়ে যাবে।'), style: TextStyle(color: p.textDim, height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('Cancel', 'বাতিল'), style: TextStyle(color: p.textDim, fontWeight: FontWeight.w600))),
          TextButton(key: const ValueKey('reset_confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.tr('Reset', 'মুছুন'), style: TextStyle(color: p.danger, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (yes == true) profile.resetScores();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([profile, BestScores.notifier]),
            builder: (context, _) {
              final items = <(IconData, String, VoidCallback, bool)>[
                (Icons.edit_rounded, context.tr('Change name', 'নাম বদলান'), () => _rename(context), false),
                (Icons.palette_rounded, context.tr('Theme & language', 'থিম ও ভাষা'), () => showSettingsSheet(context), false),
                (Icons.restart_alt_rounded, context.tr('Reset my scores', 'আমার স্কোর মুছুন'), () => _confirmReset(context), true),
              ];
              final records = BestScores.notifier.value.values.where((v) => v > 0).length;
              return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                BwPageHeader(
                  title: context.tr('My Profile', 'আমার প্রোফাইল'),
                  onBack: () => currentTab.value = 0,
                  trailing: BwTap(onTap: () => showSettingsSheet(context), child: SizedBox(width: 40, height: 40, child: Icon(Icons.settings_rounded, color: p.text, size: 22))),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  const _Avatar(),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(profile.name, key: const ValueKey('profile_name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 21, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(context.tr('Free games, played on this phone', 'ফ্রি গেম, এই ফোনেই খেলা'), style: TextStyle(color: p.textDim, fontSize: 13.5, fontWeight: FontWeight.w500)),
                    ]),
                  ),
                ]),
                const SizedBox(height: 20),
                BwCard(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: IntrinsicHeight(
                    child: Row(children: [
                      _Cell(label: context.tr('Games played', 'খেলা হয়েছে'), value: '${profile.played}'),
                      VerticalDivider(width: 1, thickness: 1, color: p.border, indent: 10, endIndent: 10),
                      _Cell(label: context.tr('Records', 'রেকর্ড'), value: '$records'),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                BwCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: p.border.withValues(alpha: .7)),
                      _MenuRow(icon: items[i].$1, label: items[i].$2, onTap: items[i].$3, danger: items[i].$4),
                    ],
                  ]),
                ),
                Padding(padding: const EdgeInsets.only(top: 18), child: Center(child: PatchLabel(color: p.textDim))),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 88,
      height: 88,
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE27A), Color(0xFFD08A10)])),
      child: Container(
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2D5A), Color(0xFF0A1226)])),
        child: ClipOval(child: Align(alignment: const Alignment(0, 1.1), child: Icon(Icons.person_rounded, size: 78, color: Colors.white.withValues(alpha: .92)))),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(children: [
          Text(label, style: TextStyle(color: p.textDim, fontSize: 12.5, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(color: p.goldText, fontSize: 22, fontWeight: FontWeight.w800, height: 1.2))),
        ]),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label, required this.onTap, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwTap(
      onTap: onTap,
      scale: .985,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: p.dark ? Colors.white.withValues(alpha: .08) : const Color(0xFF0D172D), shape: BoxShape.circle),
            child: Icon(icon, size: 20, color: p.dark ? p.gold : Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: TextStyle(color: danger ? p.danger : p.text, fontSize: 15, fontWeight: FontWeight.w600))),
          Icon(Icons.chevron_right_rounded, color: p.textDim, size: 26),
        ]),
      ),
    );
  }
}
