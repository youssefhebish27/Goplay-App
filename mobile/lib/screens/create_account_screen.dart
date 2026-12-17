// F2 part 1: P-02 Create Parent Account (+ P-02x errors) → P-02s Account created.
// Saves: name, email, password (register) + phone and language (PATCH /me).
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../google_auth.dart';
import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';
import 'pin_screens.dart';
import 'login_screens.dart';
import 'terms_screen.dart';

final _emailRx = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final _phoneRx = RegExp(r'^01[0125]\d{8}$'); // Egyptian mobile: 010 / 011 / 012 / 015 + 8 digits
final _letterRx = RegExp(r'[A-Za-z]');
final _digitRx = RegExp(r'\d');

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({super.key});

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool agreed = false, hide1 = true, hide2 = true, busy = false;

  // -> One key per field, so a failed submit can scroll to the first error (it may be off screen)
  final _keys = {
    for (final k in ['name', 'email', 'phone', 'password', 'confirm', 'terms']) k: GlobalKey(),
  };

  void _showFirstError() => WidgetsBinding.instance.addPostFrameCallback((_) {
    for (final k in _keys.keys) {
      final ctx = _keys[k]!.currentContext;
      if (errors[k] != null && ctx != null) {
        Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.15);
        return;
      }
    }
  });
  Map<String, String> errors = {};
  String? banner;

  @override
  void initState() {
    super.initState();
    Api.warmUp(); // the connection is ready before "Create" is pressed, also after a slow form
    for (final c in [name, email, phone, password, confirm]) {
      c.addListener(Api.warmUp);
    }
  }

  @override
  void dispose() {
    for (final c in [name, email, phone, password, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Typing in a field removes its red line (the others stay until the next press).
  void _clear(String key) {
    if (errors.containsKey(key)) setState(() => errors = {...errors}..remove(key));
  }

  /// The same rules as the server, checked first on the phone (P-02x).
  Map<String, String> _check() {
    final e = <String, String>{};
    final n = name.text.trim();
    if (n.length < 2 || n.length > 40) e['name'] = tr('Enter your name (2–40 letters)', 'اكتب اسمك (من 2 لـ 40 حرف)');
    if (!_emailRx.hasMatch(email.text.trim())) e['email'] = tr('Enter a valid email', 'اكتب إيميل صحيح');
    if (!_phoneRx.hasMatch(phone.text.trim())) {
      e['phone'] = tr('Use an Egyptian mobile like 01012345678', 'اكتب رقم موبايل مصري زي 01012345678');
    }
    final p = password.text;
    if (p.length < 8 || p.length > 72 || !_letterRx.hasMatch(p) || !_digitRx.hasMatch(p)) {
      e['password'] = tr('Use 8+ characters with a letter and a number', 'استخدم 8 حروف أو أكتر فيها حرف ورقم');
    }
    if (confirm.text != p) e['confirm'] = tr("Passwords don't match", 'كلمتين السر مش زي بعض');
    if (!agreed) e['terms'] = tr('Please accept the Terms to continue', 'لازم توافق على الشروط عشان تكمّل');
    return e;
  }

  Future<void> _create() async {
    FocusScope.of(context).unfocus();
    setState(() {
      errors = _check();
      banner = null;
    });
    if (errors.isNotEmpty) _showFirstError();
    if (errors.isNotEmpty || busy) return;
    setState(() => busy = true);
    final mail = email.text.trim().toLowerCase();
    try {
      await Api.register(
        name.text.trim(),
        mail,
        password.text,
        phone: phone.text.trim(),
        language: Lang.ar ? 'AR' : 'EN',
      );
      Setup.reset();
      Setup.parentName = name.text.trim();
      if (mounted) goTo(context, const AccountCreatedScreen());
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'PHONE_EXISTS') {
        setState(
          () => errors = {
            'phone': tr('This phone number is already used by another account', 'الرقم ده مستخدم في حساب تاني'),
          },
        );
        _showFirstError();
      } else if (e.status == 409) {
        setState(
          () => errors = {
            'email': tr(
              'This email already has an account. Log in instead',
              'الإيميل ده عليه حساب بالفعل. سجّل دخول بدل كده',
            ),
          },
        );
        _showFirstError();
      } else if (e.code == 'VALIDATION_ERROR') {
        setState(() => banner = tr('Check the fields and try again.', 'راجع الخانات وجرّب تاني.'));
      } else {
        setState(() => banner = e.friendly);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Terms of Use or Privacy Policy (P-33). Back comes back here with the form as it was.
  void _openTerms(int tab) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TermsScreen(tab: tab)));

  @override
  Widget build(BuildContext context) {
    const next = TextInputAction.next; // the keyboard's Next key jumps to the next box (no scrolling by hand)
    final nameF = KeyedSubtree(
      key: _keys['name'],
      child: Field(
        tr('Your name', 'اسمك'),
        name,
        hint: tr('Youssef Hebish', 'يوسف حبيش'),
        action: next,
        error: errors['name'],
        onChanged: (_) => _clear('name'),
      ),
    );
    final emailF = KeyedSubtree(
      key: _keys['email'],
      child: Field(
        tr('Email address', 'الإيميل'),
        email,
        hint: 'youssef@example.com',
        keyboard: TextInputType.emailAddress,
        textDirection: TextDirection.ltr,
        action: next,
        error: errors['email'],
        onChanged: (_) => _clear('email'),
      ),
    );
    final phoneF = KeyedSubtree(
      key: _keys['phone'],
      child: Field(
        tr('Phone number', 'رقم الموبايل'),
        phone,
        hint: tr('01012345678 (11 digits)', '01012345678'),
        keyboard: TextInputType.phone,
        textDirection: TextDirection.ltr,
        formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
        action: next,
        error: errors['phone'],
        onChanged: (_) => _clear('phone'),
      ),
    );
    final passwordF = Column(
      children: [
        KeyedSubtree(
          key: _keys['password'],
          child: Field(
            tr('Password', 'كلمة السر'),
            password,
            obscure: hide1,
            onEye: () => setState(() => hide1 = !hide1),
            textDirection: TextDirection.ltr,
            hint: tr('8+ with a letter & a number', '8+ فيها حرف ورقم'),
            action: next,
            error: errors['password'],
            onChanged: (_) => _clear('password'),
          ),
        ),
        PasswordStrength(password),
      ],
    );
    final confirmF = KeyedSubtree(
      key: _keys['confirm'],
      child: Field(
        tr('Confirm password', 'أكّد كلمة السر'),
        confirm,
        obscure: hide2,
        onEye: () => setState(() => hide2 = !hide2),
        textDirection: TextDirection.ltr,
        action: TextInputAction.done,
        error: errors['confirm'],
        onChanged: (_) => _clear('confirm'),
      ),
    );
    // a tablet (or a phone on its side): two boxes in a row, so the whole form is on one screen
    final wide = MediaQuery.sizeOf(context).width >= 640;
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 14),
        Expanded(child: b),
      ],
    );
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          maxWidth: wide ? 820 : 560,
          child: Column(
            children: [
              // the back button and the title share one line: more of the form fits without scrolling
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  children: [
                    BackSquareButton(onTap: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          tr('Create Parent Account', 'اعمل حساب الأهل'),
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (banner != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDE3E3),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            banner!,
                            style: const TextStyle(color: red, fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (wide) ...[
                        pair(nameF, phoneF),
                        emailF,
                        pair(passwordF, confirmF),
                      ] else ...[
                        nameF,
                        emailF,
                        phoneF,
                        passwordF,
                        confirmF,
                      ],
                      Row(
                        key: _keys['terms'],
                        children: [
                          Checkbox(
                            value: agreed,
                            activeColor: blue,
                            onChanged: (v) => setState(() {
                              agreed = v ?? false;
                              if (agreed) errors.remove('terms'); // ticked → the red line goes away
                            }),
                          ),
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  tr('I agree to the ', 'أنا موافق على '),
                                  style: const TextStyle(fontSize: 14, color: navy),
                                ),
                                _Link(tr('Terms of Use', 'شروط الاستخدام'), () => _openTerms(1)),
                                Text(tr(' and ', ' و'), style: const TextStyle(fontSize: 14, color: navy)),
                                _Link(tr('Privacy Policy', 'سياسة الخصوصية'), () => _openTerms(0)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (errors['terms'] != null) ErrorLine(errors['terms']!),
                      const SizedBox(height: 18),
                      BigButton(tr('Create Account', 'إنشاء الحساب'), busy: busy, onTap: _create),
                      const OrLine(),
                      const GoogleButton(),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            tr('Already have an account?', 'عندك حساب؟'),
                            style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w600),
                          ),
                          TextButton(
                            onPressed: () =>
                                Navigator.of(context)
                                    .pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen())),
                            child: Text(
                              tr('Log in', 'ادخل'),
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: blue),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// P-02s "Your account is ready!" — the next steps → Create my PIN.
class AccountCreatedScreen extends StatelessWidget {
  const AccountCreatedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final name = Setup.parentName.split(' ').first;
    return CloseAppOnBack(
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: FillScroll(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                children: [
                  const Spacer(),
                  const Sticker('assets/icons/ic_success.png', size: 130),
                  const SizedBox(height: 18),
                  Text(
                    tr('Your account is ready!', 'حسابك جاهز!'),
                    style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: navy),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('Welcome to GoPlay, $name.', 'أهلًا بيك في GoPlay يا $name.'),
                    style: const TextStyle(fontSize: 15.5, color: grey),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: const Color(0xFFEAF3FC), borderRadius: BorderRadius.circular(20)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('NEXT', 'الجاي'),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: grey),
                        ),
                        const SizedBox(height: 10),
                        _NextRow(
                          1,
                          tr('Create your Parent PIN', 'اعمل الرقم السري'),
                          tr('4 digits · 1 minute', '4 أرقام · دقيقة'),
                        ),
                        const SizedBox(height: 12),
                        _NextRow(
                          2,
                          tr('Add your child', 'ضيف طفلك'),
                          tr("and connect your child's phone", 'واربط موبايل طفلك'),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 2),
                  BigButton(
                    tr('Create my PIN', 'اعمل الرقم السري'),
                    onTap: () => goTo(context, const CreatePinScreen()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A blue underlined word that opens a page.
class _Link extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _Link(this.text, this.onTap);

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: blue,
          decoration: TextDecoration.underline,
          decorationColor: blue,
        ),
      ),
    ),
  );
}

class _NextRow extends StatelessWidget {
  final int n;
  final String title, sub;
  const _NextRow(this.n, this.title, this.sub);

  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 14,
        backgroundColor: blue,
        child: Text(
          '$n',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(width: 12),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
          ),
          Text(sub, style: const TextStyle(fontSize: 13, color: grey)),
        ],
      ),
    ],
  );
}
