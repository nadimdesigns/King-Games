import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/background.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';
import 'sheets.dart';

/// Balance card, Deposit / Withdraw, and the transaction history. All demo data (see state.dart).
class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool _all = false;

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
              final shown = _all ? wallet.txs : wallet.txs.take(4).toList();
              return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                BwPageHeader(title: context.tr('Wallet', 'ওয়ালেট', bnByDefault: true), onBack: () => currentTab.value = 0),
                const SizedBox(height: 6),
                _BalanceCard(onPlus: () => showAmountSheet(context, TxType.deposit)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _ActionPill(label: context.tr('Deposit', 'জমা দিন', bnByDefault: true), onTap: () => showAmountSheet(context, TxType.deposit))),
                  const SizedBox(width: 12),
                  Expanded(child: _ActionPill(label: context.tr('Withdraw', 'উত্তোলন', bnByDefault: true), onTap: () => showAmountSheet(context, TxType.withdraw))),
                ]),
                const SizedBox(height: 26),
                Row(children: [
                  Expanded(child: Text(context.tr('Transaction History', 'লেনদেনের ইতিহাস', bnByDefault: true), style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w700))),
                  if (wallet.txs.length > 4)
                    BwTap(
                      onTap: () => setState(() => _all = !_all),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(_all ? context.tr('See less', 'কম দেখুন', bnByDefault: true) : context.tr('See more', 'আরও দেখুন', bnByDefault: true), style: TextStyle(color: p.dark ? p.textDim : p.secondaryBorder, fontSize: 13, fontWeight: FontWeight.w600)),
                          Icon(_all ? Icons.keyboard_arrow_up_rounded : Icons.chevron_right_rounded, size: 20, color: p.dark ? p.textDim : p.secondaryBorder),
                        ]),
                      ),
                    ),
                ]),
                const SizedBox(height: 10),
                BwCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    for (var i = 0; i < shown.length; i++) ...[
                      if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: p.border.withValues(alpha: .7)),
                      _TxRow(tx: shown[i]),
                    ],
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

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.onPlus});
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: p.wallet),
        borderRadius: BorderRadius.circular(22),
        border: p.dark ? Border.all(color: p.walletBorder.withValues(alpha: .7), width: 1.5) : null,
        boxShadow: [BoxShadow(color: p.wallet.last.withValues(alpha: .45), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Row(children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(16)),
          child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFFFC21A), size: 32),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(bdt(wallet.balance), style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.15))),
            Text(context.tr('Total Balance', 'মোট ব্যালেন্স', bnByDefault: true), style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 13)),
          ]),
        ),
        BwTap(
          onTap: onPlus,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: p.dark ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9B6BFF), Color(0xFF5B34D1)]) : null,
              color: p.dark ? null : Colors.white,
              border: p.dark ? Border.all(color: Colors.white.withValues(alpha: .6)) : null,
            ),
            child: Icon(Icons.add_rounded, size: 26, color: p.dark ? Colors.white : p.wallet.last),
          ),
        ),
      ]),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return BwTap(
      onTap: onTap,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.walletAction, borderRadius: BorderRadius.circular(25), border: p.dark ? Border.all(color: p.walletBorder.withValues(alpha: .6)) : null),
        child: Text(label, style: TextStyle(color: p.walletActionText, fontSize: 16, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _TxRow extends StatelessWidget {
  const _TxRow({required this.tx});
  final Tx tx;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    final (title, icon, color, sign, amountColor) = switch (tx.type) {
      TxType.deposit => (context.tr('Deposit', 'জমা', bnByDefault: true), Icons.arrow_upward_rounded, p.success, '+', p.success),
      TxType.withdraw => (context.tr('Withdraw', 'উত্তোলন', bnByDefault: true), Icons.arrow_downward_rounded, p.danger, '-', p.danger),
      TxType.bonus => (context.tr('Bonus', 'বোনাস', bnByDefault: true), Icons.card_giftcard_rounded, p.bonus, '+', p.success),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(children: [
        Container(width: 44, height: 44, decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withValues(alpha: .4), blurRadius: 8, offset: const Offset(0, 3))]), child: Icon(icon, color: Colors.white, size: 24)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: p.text, fontSize: 15.5, fontWeight: FontWeight.w700)),
            const SizedBox(height: 1),
            Text(stamp(tx.at), style: TextStyle(color: p.textDim, fontSize: 11.5)),
          ]),
        ),
        Text('$sign${bdt(tx.amount, decimals: 0)}', style: TextStyle(color: amountColor, fontSize: 15.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
