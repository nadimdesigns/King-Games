import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';

/// Not in the mock-ups: VIP progress (driven by the wallet's total deposit), daily check-in and a few missions.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});
  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  static const _checkInReward = 10.0;
  int _streak = 2; // days already checked in this week (sample)
  bool _today = false;

  void _checkIn() {
    if (_today) return;
    wallet.addBonus(_checkInReward);
    setState(() {
      _today = true;
      _streak++;
    });
    showToast(context, context.tr('${bdt(_checkInReward, decimals: 0)} check-in bonus added (demo)', '${bdt(_checkInReward, decimals: 0)} চেক-ইন বোনাস যোগ হয়েছে (ডেমো)'));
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
            listenable: wallet,
            builder: (context, _) {
              const target = 10000.0;
              final progress = (wallet.totalDeposit / target).clamp(0.0, 1.0);
              return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                BwPageHeader(title: context.tr('Rewards', 'রিওয়ার্ডস')),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: p.wallet),
                    borderRadius: BorderRadius.circular(22),
                    border: p.dark ? Border.all(color: p.walletBorder.withValues(alpha: .7), width: 1.5) : null,
                    boxShadow: [BoxShadow(color: p.wallet.last.withValues(alpha: .45), blurRadius: 20, offset: const Offset(0, 8))],
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFC21A), size: 30),
                      const SizedBox(width: 8),
                      const Text('VIP 1', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                      const Spacer(),
                      Text('VIP 2', style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 14, fontWeight: FontWeight.w600)),
                    ]),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(value: progress, minHeight: 10, backgroundColor: Colors.white.withValues(alpha: .2), valueColor: const AlwaysStoppedAnimation(Color(0xFFFFC21A))),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr('Deposit ${bdt(target - wallet.totalDeposit > 0 ? target - wallet.totalDeposit : 0, decimals: 0)} more to reach VIP 2', 'VIP 2-এ পৌঁছাতে আরও ${bdt(target - wallet.totalDeposit > 0 ? target - wallet.totalDeposit : 0, decimals: 0)} জমা দিন'),
                      style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 12.5),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                Text(context.tr('Daily Check-in', 'ডেইলি চেক-ইন'), style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                BwCard(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
                  child: Column(children: [
                    Row(children: [
                      for (var d = 1; d <= 7; d++)
                        Expanded(
                          child: Column(children: [
                            Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: d <= _streak ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE14D), Color(0xFFFFA800)]) : null,
                                color: d <= _streak ? null : p.surfaceAlt,
                                border: Border.all(color: d <= _streak ? const Color(0xFFFFD25A) : p.border),
                              ),
                              child: d <= _streak ? const Icon(Icons.check_rounded, size: 20, color: Color(0xFF3A2200)) : Text('$d', style: TextStyle(color: p.textDim, fontSize: 13, fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(height: 4),
                            Text('D$d', style: TextStyle(color: p.textDim, fontSize: 10.5)),
                          ]),
                        ),
                    ]),
                    const SizedBox(height: 14),
                    GradientButton(
                      height: 44,
                      fontSize: 15,
                      label: _today ? context.tr('Checked in today', 'আজ চেক-ইন হয়েছে') : context.tr('Check in  +${bdt(_checkInReward, decimals: 0)}', 'চেক-ইন  +${bdt(_checkInReward, decimals: 0)}'),
                      onTap: _today ? null : _checkIn,
                      colors: _today ? [p.border, p.border] : const [Color(0xFFFFE14D), Color(0xFFFFA800)],
                      foreground: _today ? p.textDim : const Color(0xFF3A2200),
                    ),
                  ]),
                ),
                const SizedBox(height: 22),
                Text(context.tr('Missions', 'মিশন'), style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                BwCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    _Mission(icon: Icons.add_card_rounded, title: context.tr('Make your first deposit', 'প্রথম জমা দিন'), reward: '৳50', done: true),
                    Divider(height: 1, indent: 16, endIndent: 16, color: p.border.withValues(alpha: .7)),
                    _Mission(icon: Icons.sports_esports_rounded, title: context.tr('Try 3 different games', '৩টি ভিন্ন গেম খেলুন'), reward: '৳30', done: false),
                    Divider(height: 1, indent: 16, endIndent: 16, color: p.border.withValues(alpha: .7)),
                    _Mission(icon: Icons.group_add_rounded, title: context.tr('Invite a friend', 'একজন বন্ধুকে আমন্ত্রণ জানান'), reward: '৳100', done: false),
                  ]),
                ),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

class _Mission extends StatelessWidget {
  const _Mission({required this.icon, required this.title, required this.reward, required this.done});
  final IconData icon;
  final String title, reward;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: p.dark ? Colors.white.withValues(alpha: .08) : const Color(0xFF7A2228), shape: BoxShape.circle), child: Icon(icon, size: 21, color: p.dark ? p.gold : Colors.white)),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: TextStyle(color: p.text, fontSize: 14.5, fontWeight: FontWeight.w600))),
        done
            ? Icon(Icons.check_circle_rounded, color: p.success, size: 26)
            : Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: p.goldText.withValues(alpha: .15), borderRadius: BorderRadius.circular(12)),
                child: Text(reward, style: TextStyle(color: p.goldText, fontSize: 12.5, fontWeight: FontWeight.w800)),
              ),
      ]),
    );
  }
}
