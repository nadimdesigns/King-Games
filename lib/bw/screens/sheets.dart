import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../format.dart';
import '../i18n.dart';
import '../provider/auth_service.dart';
import '../provider/provider_hub.dart';
import '../state.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';
import '../widgets/tap.dart';

/// Shared bottom-sheet chrome: drag handle, title, keyboard-aware padding.
Future<T?> _sheet<T>(BuildContext context, {required String title, required Widget Function(BuildContext) body}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true, // above the bottom bar even when opened from inside the Home tab's own Navigator
    showDragHandle: false,
    builder: (ctx) {
      final p = ctx.bw;
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(3)))),
              const SizedBox(height: 16),
              Text(title, style: TextStyle(color: p.text, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              body(ctx),
            ]),
          ),
        ),
      );
    },
  );
}

/// Always-visible prefix for a field: an optional bold icon and a label such as "+880" or "৳". (InputDecoration.prefixText only
/// shows once the field is focused or has text, which left a blank gap before the hint.)
Widget _prefixLabel(BwPalette p, String label, {IconData? icon}) => Padding(
      padding: const EdgeInsets.only(left: 16, right: 10),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 22, color: p.goldText), const SizedBox(width: 8)],
        Text(label, style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w700)),
      ]),
    );

InputDecoration _field(BwPalette p, {String? hint, String? prefix, Widget? suffix, IconData? icon, Widget? prefixWidget}) {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: p.textDim),
    prefixIcon: prefixWidget ?? (prefix != null ? _prefixLabel(p, prefix.trim()) : (icon == null ? null : Icon(icon, color: p.textDim))),
    prefixIconConstraints: (prefixWidget != null || prefix != null) ? const BoxConstraints(minWidth: 0, minHeight: 0) : null,
    suffixIcon: suffix,
    filled: true,
    fillColor: p.surfaceAlt,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    enabledBorder: b(p.border),
    focusedBorder: b(p.gold, 1.6),
    errorBorder: b(p.danger),
    focusedErrorBorder: b(p.danger, 1.6),
  );
}

// ---------------------------------------------------------------- Deposit / Withdraw

Future<void> showAmountSheet(BuildContext context, TxType kind) {
  assert(kind != TxType.bonus);
  return _sheet(
    context,
    title: kind == TxType.deposit ? context.tr('Deposit', 'জমা দিন', bnByDefault: true) : context.tr('Withdraw', 'উত্তোলন', bnByDefault: true),
    body: (_) => _AmountForm(kind: kind),
  );
}

class _AmountForm extends StatefulWidget {
  const _AmountForm({required this.kind});
  final TxType kind;
  @override
  State<_AmountForm> createState() => _AmountFormState();
}

class _AmountFormState extends State<_AmountForm> {
  final _ctl = TextEditingController();
  String? _error;
  String _method = 'bkash';

  bool get _deposit => widget.kind == TxType.deposit;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = double.tryParse(_ctl.text.trim());
    String? err;
    if (v == null || v <= 0) {
      err = context.tr('Enter an amount', 'টাকার পরিমাণ লিখুন', bnByDefault: true);
    } else if (_deposit && v < WalletStore.minDeposit) {
      err = context.tr('Minimum deposit is ${bdt(WalletStore.minDeposit, decimals: 0)}', 'ন্যূনতম জমা ${bdt(WalletStore.minDeposit, decimals: 0)}', bnByDefault: true);
    } else if (_deposit && v > WalletStore.maxDeposit) {
      err = context.tr('Maximum deposit is ${bdt(WalletStore.maxDeposit, decimals: 0)}', 'সর্বোচ্চ জমা ${bdt(WalletStore.maxDeposit, decimals: 0)}', bnByDefault: true);
    } else if (!_deposit && v < WalletStore.minWithdraw) {
      err = context.tr('Minimum withdrawal is ${bdt(WalletStore.minWithdraw, decimals: 0)}', 'ন্যূনতম উত্তোলন ${bdt(WalletStore.minWithdraw, decimals: 0)}', bnByDefault: true);
    } else if (!_deposit && v > wallet.balance) {
      err = context.tr('Not enough balance', 'ব্যালেন্স যথেষ্ট নয়', bnByDefault: true);
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final amount = v!;
    final messenger = ScaffoldMessenger.of(context);
    final text = _deposit
        ? context.tr('${bdt(amount, decimals: 0)} added (demo)', '${bdt(amount, decimals: 0)} জমা হয়েছে (ডেমো)', bnByDefault: true)
        : context.tr('${bdt(amount, decimals: 0)} withdrawn (demo)', '${bdt(amount, decimals: 0)} উত্তোলন হয়েছে (ডেমো)', bnByDefault: true);
    if (_deposit) {
      wallet.deposit(amount);
      // Tell the backend (when there is one) so the deposit shows up in the admin panel and can pay the referrer. Best effort.
      unawaited(GameProviderHub.referralService.reportDeposit(amount, method: _method, clientRef: '${DateTime.now().microsecondsSinceEpoch}'));
    } else {
      wallet.withdraw(amount); // already validated above
    }
    Navigator.of(context).pop();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        '${context.tr('Available balance', 'বর্তমান ব্যালেন্স', bnByDefault: true)}: ${bdt(wallet.balance)}',
        style: TextStyle(color: p.textDim, fontSize: 13, fontWeight: FontWeight.w500),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _ctl,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
        style: TextStyle(color: p.text, fontSize: 22, fontWeight: FontWeight.w700),
        decoration: _field(p, hint: '0', prefix: '৳ ').copyWith(errorText: _error),
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _submit(),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final a in const [500, 1000, 2000, 5000])
          BwTap(
            onTap: () => setState(() {
              _ctl.text = '$a';
              _ctl.selection = TextSelection.collapsed(offset: _ctl.text.length);
              _error = null;
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(color: p.chipIdle, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.border)),
              child: Text('৳${groupInt(a)}', style: TextStyle(color: p.chipIdleText, fontSize: 13, fontWeight: FontWeight.w600)),
            ),
          ),
      ]),
      if (_deposit) ...[
        const SizedBox(height: 14),
        Text(context.tr('Pay with', 'পেমেন্ট মাধ্যম', bnByDefault: true), style: TextStyle(color: p.textDim, fontSize: 12.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (id, label) in [('bkash', 'bKash'), ('nagad', 'Nagad'), ('rocket', 'Rocket'), ('bank', context.tr('Bank', 'ব্যাংক', bnByDefault: true))])
            BwTap(
              key: ValueKey('method_$id'),
              onTap: () => setState(() => _method = id),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(
                  gradient: _method == id ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.chipActive) : null,
                  color: _method == id ? null : p.chipIdle,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.border),
                ),
                child: Text(label, style: TextStyle(color: _method == id ? p.onPrimary : p.chipIdleText, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
        ]),
      ],
      const SizedBox(height: 18),
      GradientButton(
        label: _deposit ? context.tr('Deposit', 'জমা দিন', bnByDefault: true) : context.tr('Withdraw', 'উত্তোলন', bnByDefault: true),
        onTap: _submit,
        colors: const [Color(0xFFFFE14D), Color(0xFFFFA800)],
        foreground: const Color(0xFF3A2200),
      ),
      const SizedBox(height: 10),
      Center(
        child: Text(
          context.tr('Demo mode: no real money is moved.', 'ডেমো মোড: কোনো আসল টাকা লেনদেন হয় না।', bnByDefault: true),
          style: TextStyle(color: p.textDim, fontSize: 11.5),
        ),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- Settings

Future<void> showSettingsSheet(BuildContext context) {
  return _sheet(context, title: context.tr('Settings', 'সেটিংস'), body: (_) => const _SettingsBody());
}

class _SettingsBody extends StatelessWidget {
  const _SettingsBody();

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    TextStyle label() => TextStyle(color: p.textDim, fontSize: 12.5, fontWeight: FontWeight.w600);
    return ListenableBuilder(
      listenable: Listenable.merge([bwThemeMode, langMode]),
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.tr('Appearance', 'থিম'), style: label()),
        const SizedBox(height: 8),
        _Segments<ThemeMode>(
          value: bwThemeMode.value,
          onChanged: (v) => bwThemeMode.value = v,
          options: [
            (ThemeMode.system, context.tr('System', 'সিস্টেম')),
            (ThemeMode.light, context.tr('Light', 'লাইট')),
            (ThemeMode.dark, context.tr('Dark', 'ডার্ক')),
          ],
        ),
        const SizedBox(height: 18),
        Text(context.tr('Language', 'ভাষা'), style: label()),
        const SizedBox(height: 8),
        _Segments<LangMode>(
          value: langMode.value,
          onChanged: (v) => langMode.value = v,
          options: const [(LangMode.design, 'Default'), (LangMode.en, 'English'), (LangMode.bn, 'বাংলা')],
        ),
      ]),
    );
  }
}

class _Segments<T> extends StatelessWidget {
  const _Segments({required this.value, required this.options, required this.onChanged});
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.surfaceAlt, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.border)),
      child: Row(children: [
        for (final (v, text) in options)
          Expanded(
            child: BwTap(
              onTap: () => onChanged(v),
              scale: .97,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: v == value ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: p.chipActive) : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(text, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v == value ? p.onPrimary : p.chipIdleText)),
              ),
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Login / Register

Future<void> showAuthSheet(BuildContext context, {required bool register}) {
  return _sheet(
    context,
    title: register ? context.tr('Create account', 'অ্যাকাউন্ট খুলুন') : context.tr('Login', 'লগইন'),
    body: (_) => _AuthForm(startAsRegister: register),
  );
}

class _AuthForm extends StatefulWidget {
  const _AuthForm({required this.startAsRegister});
  final bool startAsRegister;
  @override
  State<_AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<_AuthForm> {
  late bool _register = widget.startAsRegister;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController();
  final _ref = TextEditingController();
  bool _hide = true;
  bool _busy = false;
  String? _phoneErr, _passErr, _nameErr, _serverErr;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _pass.dispose();
    _ref.dispose();
    super.dispose();
  }

  String _authMessage(AuthException e) {
    switch (e.error) {
      case AuthError.invalidCredentials:
        return context.tr('Wrong phone number or password', 'ফোন নম্বর বা পাসওয়ার্ড ভুল');
      case AuthError.accountBanned:
        return context.tr('This account has been suspended. Contact support.', 'এই অ্যাকাউন্ট স্থগিত করা হয়েছে। সাপোর্টের সাথে যোগাযোগ করুন।');
      case AuthError.phoneTaken:
        return context.tr('This phone number already has an account', 'এই ফোন নম্বরে অ্যাকাউন্ট আছে');
      case AuthError.tooManyAttempts:
        return context.tr('Too many attempts. Try again in a minute', 'অনেকবার চেষ্টা হয়েছে। এক মিনিট পরে চেষ্টা করুন');
      case AuthError.invalidInput:
        return context.tr('Please check what you entered', 'আপনার দেওয়া তথ্য দেখে নিন');
      case AuthError.invalidReferral:
        return context.tr('This referral code is not valid. Check it, or leave it empty.', 'রেফারেল কোডটি সঠিক নয়। দেখে নিন, অথবা ফাঁকা রাখুন।');
      case AuthError.network:
        return context.tr('No connection. Check your internet', 'সংযোগ নেই। ইন্টারনেট দেখুন');
      default:
        return context.tr('Something went wrong. Try again', 'কিছু একটা ভুল হয়েছে। আবার চেষ্টা করুন');
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final phoneOk = RegExp(r'^\d{10,11}$').hasMatch(_phone.text.trim());
    final passOk = _pass.text.length >= 6;
    final nameOk = !_register || _name.text.trim().isNotEmpty;
    setState(() {
      _phoneErr = phoneOk ? null : context.tr('Enter a valid phone number', 'সঠিক ফোন নম্বর দিন');
      _passErr = passOk ? null : context.tr('At least 6 characters', 'কমপক্ষে ৬ অক্ষর');
      _nameErr = nameOk ? null : context.tr('Enter your name', 'আপনার নাম লিখুন');
      _serverErr = null;
    });
    if (!(phoneOk && passOk && nameOk)) return;
    setState(() => _busy = true);
    final svc = GameProviderHub.authService; // the backend when one is configured, otherwise the offline demo
    try {
      final phone = _phone.text.trim();
      final session = _register ? await svc.register(name: _name.text.trim(), phone: phone, password: _pass.text, referralCode: _ref.text.trim()) : await svc.login(phone: phone, password: _pass.text);
      if (!mounted) return;
      Navigator.of(context).pop();
      await auth.signInWith(session);
    } on AuthException catch (e) {
      if (mounted) setState(() => _serverErr = _authMessage(e));
    } catch (_) {
      if (mounted) setState(() => _serverErr = _authMessage(const AuthException(AuthError.unknown)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.bw;
    TextStyle input() => TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w600);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_register) ...[
        TextField(controller: _name, textCapitalization: TextCapitalization.words, style: input(), decoration: _field(p, hint: context.tr('Full name', 'পুরো নাম'), icon: Icons.person_rounded).copyWith(errorText: _nameErr)),
        const SizedBox(height: 12),
      ],
      TextField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
        style: input(),
        decoration: _field(p, hint: context.tr('Phone number', 'ফোন নম্বর'), prefixWidget: _prefixLabel(p, '+880', icon: Icons.phone_rounded)).copyWith(errorText: _phoneErr),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _pass,
        obscureText: _hide,
        style: input(),
        onSubmitted: (_) => _submit(),
        decoration: _field(
          p,
          hint: context.tr('Password', 'পাসওয়ার্ড'),
          icon: Icons.lock_rounded,
          suffix: IconButton(icon: Icon(_hide ? Icons.visibility_rounded : Icons.visibility_off_rounded, color: p.textDim), onPressed: () => setState(() => _hide = !_hide)),
        ).copyWith(errorText: _passErr),
      ),
      if (_register) ...[
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('auth_referral'),
          controller: _ref,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 -]')), LengthLimitingTextInputFormatter(14), TextInputFormatter.withFunction((o, n) => n.copyWith(text: n.text.toUpperCase()))], // codes are capitals
          style: input(),
          decoration: _field(p, hint: context.tr('Referral code (optional)', 'রেফারেল কোড (ঐচ্ছিক)'), icon: Icons.card_giftcard_rounded),
        ),
      ],
      if (_serverErr != null) ...[
        const SizedBox(height: 10),
        Text(_serverErr!, key: const ValueKey('auth_error'), style: TextStyle(color: p.danger, fontSize: 13.5, fontWeight: FontWeight.w600)),
      ],
      const SizedBox(height: 18),
      GradientButton(key: const ValueKey('auth_submit'), label: _busy ? '…' : (_register ? context.tr('Register', 'রেজিস্টার') : context.tr('Login', 'লগইন')), onTap: _busy ? null : _submit),
      const SizedBox(height: 10),
      Center(
        child: BwTap(
          onTap: () => setState(() => _register = !_register),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              _register ? context.tr('Already have an account? Login', 'অ্যাকাউন্ট আছে? লগইন করুন') : context.tr('New here? Create an account', 'নতুন? অ্যাকাউন্ট খুলুন'),
              style: TextStyle(color: p.dark ? p.gold : p.secondaryBorder, fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
      Center(child: Text(context.tr('Demo build: any details sign you in.', 'ডেমো বিল্ড: যেকোনো তথ্য দিলেই ঢোকা যাবে।'), style: TextStyle(color: p.textDim, fontSize: 11.5))),
    ]);
  }
}
