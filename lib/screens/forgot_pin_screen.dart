// Forgot PIN (from C-20 Exit Child Mode and P-28 Change PIN): the parent proves it's them with the
// account password (or Google, for an account made with Google), then types a new PIN twice.
// Returns true when the new PIN is saved.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../google_auth.dart';
import '../lang.dart';
import '../theme.dart';
import '../widgets.dart';
import 'pin_screens.dart';

class ForgotPinScreen extends StatefulWidget {
  const ForgotPinScreen({super.key});

  @override
  State<ForgotPinScreen> createState() => _ForgotPinScreenState();
}

class _ForgotPinScreenState extends State<ForgotPinScreen> {
  final password = TextEditingController();
  Me? me;
  int step = 0; // 0 prove it's you · 1 new PIN · 2 the new PIN again
  String pin = '', fresh = '';
  String? googleToken, error, message;
  bool busy = false, wrong = false, show = false;

  @override
  void initState() {
    super.initState();
    _loadMe();
  }

  Future<void> _loadMe() async {
    try {
      final m = await Api.me();
      if (mounted) setState(() => me = m);
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.friendly);
    }
  }

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  void _toPin() => setState(() {
    step = 1;
    pin = '';
    error = null;
    message = null;
  });

  void _withPassword() {
    if (password.text.isEmpty) {
      return setState(() => error = tr('Type your account password', 'اكتب كلمة سر الحساب'));
    }
    FocusScope.of(context).unfocus();
    _toPin();
  }

  Future<void> _withGoogle() async {
    setState(() => busy = true);
    try {
      final t = await GoogleAuth.idToken();
      if (t == null) return; // closed Google's window
      googleToken = t;
      _toPin();
    } catch (_) {
      if (mounted) setState(() => error = tr("Google didn't answer. Try again.", 'جوجل مردش. جرّب تاني.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _digit(String d) {
    if (pin.length >= 4 || wrong || busy) return;
    setState(() {
      pin += d;
      message = null;
    });
    if (pin.length == 4) _full();
  }

  void _delete() {
    if (pin.isEmpty || wrong || busy) return;
    setState(() => pin = pin.substring(0, pin.length - 1));
  }

  void _fail(String text, {int backTo = -1}) {
    HapticFeedback.heavyImpact();
    setState(() {
      wrong = true;
      message = text;
    });
    Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        wrong = false;
        pin = '';
        if (backTo >= 0) step = backTo;
      });
    });
  }

  Future<void> _full() async {
    if (step == 1) {
      if (isWeakPin(pin)) return _fail(tr('Choose a PIN that is harder to guess', 'اختار رقم صعب حد يخمّنه'));
      fresh = pin;
      setState(() {
        step = 2;
        pin = '';
      });
      return;
    }
    if (pin != fresh) return _fail(tr("The PINs don't match. Try again.", 'الرقمين مش زي بعض. جرّب تاني.'), backTo: 1);
    setState(() => busy = true);
    try {
      await Api.resetPin(fresh, password: googleToken == null ? password.text : null, googleIdToken: googleToken);
      HapticFeedback.lightImpact();
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (!mounted) return;
      final back = e.code == 'WRONG_PASSWORD' || e.code == 'GOOGLE_MISMATCH' || e.code == 'NO_PASSWORD';
      setState(() {
        busy = false;
        pin = '';
        if (back) {
          step = 0;
          googleToken = null;
          error = switch (e.code) {
            'WRONG_PASSWORD' => tr('The password is wrong', 'كلمة السر غلط'),
            'GOOGLE_MISMATCH' => tr(
              'Use the Google account you log in to GoPlay with',
              'استخدم حساب جوجل اللي بتدخل بيه GoPlay',
            ),
            _ => e.friendly,
          };
        } else {
          step = 1;
          message = e.code == 'WEAK_PIN'
              ? tr('Choose a PIN that is harder to guess', 'اختار رقم صعب حد يخمّنه')
              : e.friendly;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PhoneWidth(
        child: Column(
          children: [
            TopBar(tr('Forgot PIN', 'نسيت الـ PIN'), onBack: () => Navigator.of(context).pop(false)),
            Expanded(child: step == 0 ? _prove() : _newPin()),
          ],
        ),
      ),
    ),
  );

  /// Step 1: the account password, or Google.
  Widget _prove() {
    final m = me;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      children: [
        const Center(child: Sticker('assets/icons/ic_goldkey.png', size: 96)),
        const SizedBox(height: 14),
        Text(
          tr("Let's make a new PIN", 'يلا نعمل PIN جديد'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 6),
        Text(
          m == null || m.hasPassword
              ? tr('First, type your GoPlay account password.', 'الأول، اكتب كلمة سر حساب GoPlay.')
              : tr(
                  'Your account uses Google. Confirm with the same Google account.',
                  'حسابك بجوجل. أكّد بنفس حساب جوجل.',
                ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: grey, height: 1.4),
        ),
        const SizedBox(height: 22),
        if (m == null && error == null)
          const Center(child: CircularProgressIndicator())
        else if (m == null)
          Text(
            error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: red, fontWeight: FontWeight.w700),
          )
        else if (m.hasPassword) ...[
          TextField(
            controller: password,
            obscureText: !show,
            autofocus: true,
            onChanged: (_) => error == null ? null : setState(() => error = null),
            onSubmitted: (_) => _withPassword(),
            decoration: InputDecoration(
              labelText: tr('Account password', 'كلمة سر الحساب'),
              errorText: error,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              suffixIcon: IconButton(
                icon: Icon(show ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: grey),
                onPressed: () => setState(() => show = !show),
              ),
            ),
          ),
          const SizedBox(height: 18),
          BigButton(tr('Continue', 'كمّل'), onTap: _withPassword),
        ] else ...[
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: red, fontWeight: FontWeight.w700),
              ),
            ),
          BigButton(tr('Confirm with Google', 'أكّد بجوجل'), busy: busy, onTap: busy ? null : _withGoogle),
        ],
      ],
    );
  }

  /// Steps 2 and 3: the new PIN twice.
  Widget _newPin() => Column(
    children: [
      const Spacer(),
      const Sticker('assets/icons/ic_lock.png', size: 88),
      const SizedBox(height: 12),
      Text(
        step == 1 ? tr('Your new PIN', 'الـ PIN الجديد') : tr('The new PIN again', 'الـ PIN الجديد تاني'),
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 22),
      PinDots(pin.length, wrong: wrong),
      SizedBox(
        height: 40,
        child: Center(
          child: Text(
            message ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(color: red, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      const Spacer(),
      busy
          ? const Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator())
          : PinPad(onDigit: _digit, onDelete: _delete),
      const SizedBox(height: 18),
    ],
  );
}
