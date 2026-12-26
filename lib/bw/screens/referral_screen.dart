import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../coin_rate.dart';
import '../format.dart';
import '../i18n.dart';
import '../provider/provider_hub.dart';
import '../referral/referral_service.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';

/// Opens the Refer & Earn page above the bottom bar.
Future<void> showReferralScreen(BuildContext context) => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const ReferralScreen()));

/// The player's own code, how the program pays, and the friends who joined with it.
class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});
  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  late Future<ReferralInfo> _f = GameProviderHub.referralService.load();

  void _reload() {
    final f = GameProviderHub.referralService.load();
    setState(() {
      _f = f;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final demo = GameProviderHub.referralService.isDemo;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BwBackground(
        child: SafeArea(
          child: FutureBuilder<ReferralInfo>(
            future: _f,
            builder: (context, snap) {
              final header = BwPageHeader(title: context.tr('Refer & Earn', 'রেফার করুন ও আয় করুন'), onBack: () => Navigator.of(context).maybePop());
              if (snap.hasError) {
                return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                  header,
                  const SizedBox(height: 60),
                  Icon(Icons.cloud_off_rounded, size: 48, color: p.textDim),
                  const SizedBox(height: 10),
                  Text(context.tr('Could not load your referral details.', 'আপনার রেফারেলের তথ্য লোড করা যায়নি।'), key: const ValueKey('referral_error'), textAlign: TextAlign.center, style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 14),
                  Center(child: FilledButton(key: const ValueKey('referral_retry'), onPressed: _reload, child: Text(context.tr('Try again', 'আবার চেষ্টা করুন')))),
                ]);
              }
              final info = snap.data;
              if (info == null) return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [header, const SizedBox(height: 80), const Center(child: CircularProgressIndicator())]);
              return RefreshIndicator(
                onRefresh: () async {
                  _reload();
                  await _f.then<void>((_) {}, onError: (Object _) {});
                },
                child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 0, 16, 28), children: [
                  header,
                  _Hero(info: info),
                  const SizedBox(height: 14),
                  if (!info.enabled)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Container(
                        key: const ValueKey('referral_paused'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: p.gold.withValues(alpha: .15), border: Border.all(color: p.gold), borderRadius: BorderRadius.circular(14)),
                        child: Text(context.tr('The referral program is paused right now. Your code will work again when it is back on.', 'রেফারেল প্রোগ্রাম এখন বন্ধ আছে। চালু হলে আপনার কোড আবার কাজ করবে।'), style: TextStyle(color: p.goldText, fontWeight: FontWeight.w600, height: 1.35)),
                      ),
                    ),
                  _CodeCard(info: info),
                  const SizedBox(height: 14),
                  _Stats(info: info),
                  const SizedBox(height: 14),
                  _Steps(info: info),
                  const SizedBox(height: 14),
                  _Friends(info: info),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      demo
                          ? context.tr('Demo: the friends above are examples and nothing is paid.', 'ডেমো: উপরের বন্ধুরা উদাহরণ মাত্র, কিছুই দেওয়া হয় না।')
                          : context.tr('Rewards are play coins. Fake or self-made accounts are not allowed and are banned without payout.', 'রিওয়ার্ড প্লে কয়েন। ভুয়া বা নিজের বানানো অ্যাকাউন্ট নিষিদ্ধ; ধরা পড়লে ব্যান ও রিওয়ার্ড বাতিল।'),
                      key: const ValueKey('referral_footer'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textDim, fontSize: 11.5, height: 1.35),
                    ),
                  ),
                ]),
              );
            },
          ),
        ),
      ),
    );
  }
}

String _coins(double v) => money(v, decimals: 0);

class _Hero extends StatelessWidget {
  const _Hero({required this.info});
  final ReferralInfo info;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8E2C34), Color(0xFF4A171B)]),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE3B04B), width: 1.5),
        boxShadow: [BoxShadow(color: const Color(0xFF4A171B).withValues(alpha: .4), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.tr('Invite friends, earn ${_coins(info.referrerReward)} coins each', 'বন্ধুদের আমন্ত্রণ জানান, প্রতিজনে ${_coins(info.referrerReward)} কয়েন আয় করুন'), key: const ValueKey('referral_headline'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1.25)),
            const SizedBox(height: 6),
            Text(context.tr('Your friend gets ${_coins(info.refereeBonus)} coins just for joining with your code. (${coinRate(context)})', 'আপনার কোড দিয়ে যোগ দিলেই বন্ধু পায় ${_coins(info.refereeBonus)} কয়েন। (${coinRate(context)})'), style: TextStyle(color: Colors.white.withValues(alpha: .92), fontSize: 12.5, height: 1.35)),
          ]),
        ),
        const SizedBox(width: 8),
        const Text('🤝', style: TextStyle(fontSize: 56)),
      ]),
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.info});
  final ReferralInfo info;

  void _copy(BuildContext context, String text, String done) {
    Clipboard.setData(ClipboardData(text: text));
    showToast(context, done);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final message = context.tr('Join me on KING GAMES! Sign up with my referral code ${info.code} and get ${_coins(info.refereeBonus)} bonus coins.', 'KING GAMES-এ আমার সাথে যোগ দিন! আমার রেফারেল কোড ${info.code} দিয়ে সাইন আপ করে ${_coins(info.refereeBonus)} বোনাস কয়েন পান।');
    return BwCard(
      child: Column(children: [
        Text(context.tr('Your referral code', 'আপনার রেফারেল কোড'), style: TextStyle(color: p.textDim, fontSize: 12.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.border)),
          child: FittedBox(fit: BoxFit.scaleDown, child: SelectableText(info.code, key: const ValueKey('referral_code'), style: TextStyle(color: p.goldText, fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 3))),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: GradientButton(key: const ValueKey('referral_copy'), label: context.tr('Copy code', 'কোড কপি'), icon: Icons.copy_rounded, height: 46, fontSize: 14.5, onTap: () => _copy(context, info.code, context.tr('Code ${info.code} copied', 'কোড ${info.code} কপি হয়েছে')))),
          const SizedBox(width: 10),
          Expanded(child: GradientButton(key: const ValueKey('referral_copy_msg'), label: context.tr('Copy invite', 'ইনভাইট কপি'), icon: Icons.share_rounded, height: 46, fontSize: 14.5, colors: const [Color(0xFFFFE14D), Color(0xFFFFA800)], foreground: const Color(0xFF3A2200), onTap: () => _copy(context, message, context.tr('Invite message copied. Paste it in a chat.', 'ইনভাইট মেসেজ কপি হয়েছে। চ্যাটে পেস্ট করুন।')))),
        ]),
      ]),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.info});
  final ReferralInfo info;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    Widget cell(String key, String label, String value) => Expanded(
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, key: ValueKey(key), style: TextStyle(color: p.goldText, fontSize: 22, fontWeight: FontWeight.w800))),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: TextStyle(color: p.textDim, fontSize: 11.5, fontWeight: FontWeight.w600)),
          ]),
        );
    return BwCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: IntrinsicHeight(
        child: Row(children: [
          cell('referral_joined', context.tr('Friends joined', 'যোগ দিয়েছে'), '${info.joined}'),
          VerticalDivider(width: 1, color: p.border),
          cell('referral_deposited', context.tr('Deposited', 'জমা দিয়েছে'), '${info.deposited}'),
          VerticalDivider(width: 1, color: p.border),
          cell('referral_earned', context.tr('Coins earned', 'আয় (কয়েন)'), _coins(info.earned)),
        ]),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.info});
  final ReferralInfo info;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final steps = [
      context.tr('Share your code with a friend.', 'আপনার কোড বন্ধুকে দিন।'),
      context.tr('They sign up with it and get ${_coins(info.refereeBonus)} coins.', 'সে কোড দিয়ে সাইন আপ করে ${_coins(info.refereeBonus)} কয়েন পায়।'),
      context.tr('When they first deposit ${bdt(info.minDeposit, decimals: 0)} or more, you get ${_coins(info.referrerReward)} coins (${coinsInTaka(info.referrerReward)}).', 'সে প্রথমবার ${bdt(info.minDeposit, decimals: 0)} বা বেশি জমা দিলে আপনি পান ${_coins(info.referrerReward)} কয়েন (${coinsInTaka(info.referrerReward)})।'),
    ];
    return BwCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('How it works', 'কীভাবে কাজ করে'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 24, height: 24, alignment: Alignment.center, decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: p.primary)), child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800))),
              const SizedBox(width: 10),
              Expanded(child: Text(steps[i], style: TextStyle(color: p.text, fontSize: 13.5, height: 1.35))),
            ]),
          ),
        const SizedBox(height: 2),
        Text(coinRateNote(context), key: const ValueKey('referral_rate'), style: TextStyle(color: p.textDim, fontSize: 11.5, height: 1.35)),
      ]),
    );
  }
}

class _Friends extends StatelessWidget {
  const _Friends({required this.info});
  final ReferralInfo info;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 6), child: Text(context.tr('Your friends', 'আপনার বন্ধুরা'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w800))),
        if (info.invited.isEmpty)
          Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: Text(context.tr('Nobody has joined with your code yet.', 'এখনও কেউ আপনার কোড দিয়ে যোগ দেয়নি।'), key: const ValueKey('referral_empty'), style: TextStyle(color: p.textDim))),
        for (var i = 0; i < info.invited.length; i++) ...[
          if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: p.border.withValues(alpha: .7)),
          _FriendRow(info.invited[i]),
        ],
      ]),
    );
  }
}

class _FriendRow extends StatelessWidget {
  const _FriendRow(this.f);
  final ReferredFriend f;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final (label, color) = switch (f.status) {
      'rewarded' => (context.tr('Deposited', 'জমা দিয়েছে'), p.success),
      'blocked' => (context.tr('No reward', 'রিওয়ার্ড নেই'), p.danger),
      _ => (context.tr('Joined', 'যোগ দিয়েছে'), p.textDim),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        CircleAvatar(radius: 19, backgroundColor: p.surfaceAlt, child: Icon(Icons.person_rounded, color: p.textDim, size: 22)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(f.name, style: TextStyle(color: p.text, fontWeight: FontWeight.w700, fontSize: 14.5)),
          Text(stamp(f.joinedAt), style: TextStyle(color: p.textDim, fontSize: 11.5)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(f.reward > 0 ? '+${_coins(f.reward)}' : '–', style: TextStyle(color: f.reward > 0 ? p.success : p.textDim, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(label, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ]),
      ]),
    );
  }
}
