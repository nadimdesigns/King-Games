import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'referral_screen.dart';
import 'sheets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context) async {
    final p = context.bw;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('Log out?', 'লগ আউট করবেন?', bnByDefault: true), style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 18)),
        content: Text(ctx.tr('You can log back in at any time.', 'আপনি যেকোনো সময় আবার লগইন করতে পারবেন।', bnByDefault: true), style: TextStyle(color: p.textDim)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.tr('Cancel', 'বাতিল', bnByDefault: true), style: TextStyle(color: p.textDim, fontWeight: FontWeight.w600))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.tr('Log out', 'লগ আউট', bnByDefault: true), style: TextStyle(color: p.danger, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    if (yes == true) auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    void soon() => showToast(context, context.tr('Coming soon', 'শীঘ্রই আসছে', bnByDefault: true));
    final items = <(IconData, String, VoidCallback)>[
      (Icons.account_circle_rounded, context.tr('My Account', 'আমার হিসাব', bnByDefault: true), soon),
      (Icons.history_rounded, context.tr('Bet History', 'বেট ইতিহাস', bnByDefault: true), soon),
      (Icons.group_add_rounded, context.tr('Referral', 'রেফারেল', bnByDefault: true), () => showReferralScreen(context)),
      (Icons.support_agent_rounded, context.tr('Support Center', 'সাপোর্ট সেন্টার', bnByDefault: true), soon),
      (Icons.description_rounded, context.tr('Rules & Terms', 'নিয়ম ও শর্তাবলী', bnByDefault: true), soon),
      (Icons.logout_rounded, context.tr('Log out', 'লগ আউট', bnByDefault: true), () => _confirmLogout(context)),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([wallet, auth]),
            builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              BwPageHeader(
                title: context.tr('My Profile', 'আমার প্রোফাইল', bnByDefault: true),
                trailing: BwTap(onTap: () => showSettingsSheet(context), child: SizedBox(height: 48, child: Icon(Icons.settings_rounded, color: p.text, size: 26))),
              ),
              const SizedBox(height: 8),
              Row(children: [
                _Avatar(onEdit: () => showToast(context, context.tr('Photo upload is not available in the demo', 'ডেমোতে ছবি আপলোড করা যায় না', bnByDefault: true))),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(auth.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 21, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('ID: ${auth.id}', style: TextStyle(color: p.textDim, fontSize: 13.5, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    const _VipPill(),
                  ]),
                ),
              ]),
              const SizedBox(height: 20),
              _Stats(deposit: wallet.totalDeposit, bonus: wallet.totalBonus),
              const SizedBox(height: 16),
              BwCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: p.border.withValues(alpha: .7)),
                    _MenuRow(icon: items[i].$1, label: items[i].$2, onTap: items[i].$3, danger: i == items.length - 1),
                  ],
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.onEdit});
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 88,
          height: 88,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: p.dark ? const [Color(0xFF39E27B), Color(0xFF0E9F4A)] : const [Color(0xFF6AA8FF), Color(0xFF1E5BFF)])),
          child: Container(
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2B3A67), Color(0xFF0E1630)])),
            child: ClipOval(child: Align(alignment: const Alignment(0, 1.1), child: Icon(Icons.person_rounded, size: 78, color: Colors.white.withValues(alpha: .92)))),
          ),
        ),
        Positioned(
          right: -2,
          bottom: 0,
          child: BwTap(
            onTap: onEdit,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.primary), border: Border.all(color: Colors.white, width: 1.6)),
              child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
            ),
          ),
        ),
      ]),
    );
  }
}

class _VipPill extends StatelessWidget {
  const _VipPill();
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB650F7), Color(0xFF7A2BE0)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: .5)),
      ),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.workspace_premium_rounded, size: 15, color: Color(0xFFFFE14D)),
        SizedBox(width: 4),
        Text('VIP', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: .5, height: 1.3)),
      ]),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.deposit, required this.bonus});
  final double deposit, bonus;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    Widget cell(String label, double v, {Color? bg}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: bg == null ? null : BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              Text(label, style: TextStyle(color: p.statLabel, fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, child: Text(bdt(v), style: TextStyle(color: p.goldText, fontSize: 20, fontWeight: FontWeight.w800, height: 1.2))),
            ]),
          ),
        );
    final dep = context.tr('Total Deposit', 'মোট জমা', bnByDefault: true);
    final bon = context.tr('Total Bonus', 'মোট বোনাস', bnByDefault: true);
    if (p.dark) {
      return BwCard(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: IntrinsicHeight(child: Row(children: [cell(dep, deposit), VerticalDivider(width: 1, thickness: 1, color: p.border, indent: 10, endIndent: 10), cell(bon, bonus)])),
      );
    }
    return Row(children: [cell(dep, deposit, bg: p.statDeposit), const SizedBox(width: 12), cell(bon, bonus, bg: p.statBonus)]);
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
            decoration: BoxDecoration(color: p.dark ? Colors.white.withValues(alpha: .08) : const Color(0xFF1B4FD8), shape: BoxShape.circle),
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
