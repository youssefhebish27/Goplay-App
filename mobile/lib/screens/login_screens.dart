// Chapter 5 — a parent who already has an account:
// P-01 Log In (+ P-01x field errors, P-01y wrong email or password, P-01z too many tries, P-01e log in again)
// → where the parent stopped (PIN / Add child / Rules / Connect / Home).
// Forgot password: P-03 (+ P-03x) → P-04 Check your email → P-04m the email → P-05 New password
// (+ P-05x link expired) → P-05s Password changed → P-01.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../google_auth.dart';
import '../setup.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'create_account_screen.dart';
import 'start_screens.dart';
import '../lang.dart';

final _emailRx = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
final _letter = RegExp(r'[A-Za-z]');
final _digit = RegExp(r'\d');

String _mmss(int sec) => '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';

/// The coloured note at the top of a form: red (wrong), amber (wait) or blue (information).
class _Banner extends StatelessWidget {
  final String emoji;
  final Color color, background;
  final List<InlineSpan> text;
  const _Banner(this.emoji, this.color, this.background, this.text);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(16)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 18)),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(children: text),
            style: TextStyle(fontSize: 14, height: 1.4, color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// A blue text link ("Forgot Password?", "Log In").
class _Link extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final double size;
  const _Link(this.text, this.onTap, {this.size = 14.5});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Text(
        text,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: blue),
      ),
    ),
  );
}

/// "New to GoPlay? Create an account" — a grey question and a blue link, centred.
Widget _askLine(String ask, String link, VoidCallback onTap) => Padding(
  padding: const EdgeInsets.only(top: 18),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        ask,
        style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w600),
      ),
      _Link(link, onTap, size: 14),
    ],
  ),
);

/// The back square at the top of these screens.
Widget _backRow(VoidCallback onTap, {Widget? end}) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
  child: Row(
    children: [
      BackSquareButton(onTap: onTap),
      const Spacer(),
      ?end,
    ],
  ),
);

// ============================================================================
// P-01 Log In
// ============================================================================

class LoginScreen extends StatefulWidget {
  final String? email;

  /// P-01e: why the parent has to log in again (blue banner), e.g. after the password changed.
  final String? notice;
  const LoginScreen({super.key, this.email, this.notice});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final email = TextEditingController(text: widget.email ?? '');
  final password = TextEditingController();
  final passwordFocus = FocusNode();
  Map<String, String> errors = {};
  bool hide = true, busy = false, wrongPair = false;
  int wrongTries = 0;
  String? problem; // server / network trouble
  DateTime? lockedUntil; // P-01z
  Timer? tick;

  @override
  void initState() {
    super.initState();
    Api.warmUp(); // the connection is ready before "Log in" is pressed
    for (final c in [email, password]) {
      c.addListener(Api.warmUp);
    }
    if (widget.email != null) WidgetsBinding.instance.addPostFrameCallback((_) => passwordFocus.requestFocus());
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    passwordFocus.dispose();
    tick?.cancel();
    super.dispose();
  }

  int get _waitSec => lockedUntil == null ? 0 : lockedUntil!.difference(DateTime.now()).inSeconds.clamp(0, 99999);

  void _back() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      goTo(context, const WelcomeScreen());
    }
  }

  void _forgot() =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: email.text.trim().toLowerCase())));

  /// Log In: check the fields (P-01x), then ask the server (P-01y / P-01z), then open where the parent stopped.
  Future<void> _login() async {
    if (busy || _waitSec > 0) return;
    FocusScope.of(context).unfocus();
    final mail = email.text.trim().toLowerCase();
    final e = <String, String>{};
    if (!_emailRx.hasMatch(mail)) {
      e['email'] = tr('Enter a valid email, like name@mail.com', 'اكتب إيميل صح، زي name@mail.com');
    }
    if (password.text.isEmpty) e['password'] = tr('Enter your password', 'اكتب كلمة السر');
    setState(() {
      errors = e;
      problem = null;
    });
    if (e.isNotEmpty) return;
    setState(() => busy = true);
    try {
      final me = await Api.login(mail, password.text);
      Setup.reset();
      if (mounted) await openStep(context, me);
    } on ApiError catch (err) {
      if (!mounted) return;
      if (err.status == 401 || err.code == 'VALIDATION_ERROR') {
        // P-01y: one message for both fields; the email stays, the password is cleared and focused
        setState(() {
          wrongPair = true;
          wrongTries++;
          password.clear();
        });
        passwordFocus.requestFocus();
      } else if (err.status == 429) {
        setState(() => lockedUntil = DateTime.now().add(Duration(seconds: err.retryAfterSec)));
        tick?.cancel();
        tick = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) return t.cancel();
          setState(() {});
          if (_waitSec == 0) {
            t.cancel();
            setState(() => lockedUntil = null);
          }
        });
      } else {
        setState(() => problem = err.friendly);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _typing(String field) {
    if (errors.containsKey(field) || wrongPair) {
      setState(() {
        errors = {...errors}..remove(field);
        wrongPair = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final wait = _waitSec;
    Widget? banner;
    if (wait > 0) {
      banner = _Banner('⏳', amberText, amberBg, [
        TextSpan(
          text: tr(
            'Too many tries. For your safety, wait a little or reset your password. ',
            'محاولات كتير. عشان أمانك، استنى شوية أو غيّر كلمة السر. ',
          ),
        ),
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: _inline(tr('Reset password', 'غيّر كلمة السر'), _forgot),
        ),
      ]);
    } else if (wrongPair) {
      banner = _Banner('⚠️', red, const Color(0xFFFDE3E3), [
        TextSpan(
          text: tr(
            'Email or password is wrong. Check both and try again. ',
            'الإيميل أو كلمة السر غلط. راجعهم وجرّب تاني. ',
          ),
        ),
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: _inline(tr('Forgot your password?', 'نسيت كلمة السر؟'), _forgot, bold: wrongTries >= 3),
        ),
      ]);
    } else if (problem != null) {
      banner = _Banner('📡', red, const Color(0xFFFDE3E3), [TextSpan(text: problem)]);
    } else if (widget.notice != null) {
      banner = _Banner('ℹ️', const Color(0xFF1B5FA8), const Color(0xFFE3F0FD), [TextSpan(text: widget.notice)]);
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                _backRow(_back),
                Expanded(
                  child: FillScroll(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('Welcome Back! 👋', 'أهلًا بيك تاني! 👋'),
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr("Log in to manage your child's adventures.", 'ادخل عشان تتابع مغامرات طفلك.'),
                          style: TextStyle(fontSize: 15, color: grey),
                        ),
                        const SizedBox(height: 22),
                        ?banner,
                        Field(
                          tr('Email address', 'الإيميل'),
                          email,
                          hint: 'youssef@example.com',
                          keyboard: TextInputType.emailAddress,
                          textDirection: TextDirection.ltr,
                          error: errors['email'],
                          bad: wrongPair,
                          onChanged: (_) => _typing('email'),
                        ),
                        Field(
                          tr('Password', 'كلمة السر'),
                          password,
                          hint: tr('Enter your password', 'اكتب كلمة السر'),
                          focus: passwordFocus,
                          obscure: hide,
                          onEye: () => setState(() => hide = !hide),
                          textDirection: TextDirection.ltr,
                          error: errors['password'],
                          bad: wrongPair,
                          onChanged: (_) => _typing('password'),
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: _Link(tr('Forgot Password?', 'نسيت كلمة السر؟'), _forgot),
                        ),
                        const SizedBox(height: 10),
                        BigButton(
                          wait > 0
                              ? tr('Try again in ${_mmss(wait)}', 'جرّب تاني بعد ${_mmss(wait)}')
                              : tr('Log In', 'دخول'),
                          busy: busy,
                          onTap: wait > 0 ? null : _login,
                        ),
                        const OrLine(),
                        const GoogleButton(),
                        const Spacer(),
                        Center(
                          child: _askLine(
                            tr('New to GoPlay?', 'جديد على GoPlay؟'),
                            tr('Create an account', 'اعمل حساب'),
                            () =>
                                Navigator.of(context)
                                    .pushReplacement(MaterialPageRoute(builder: (_) => const CreateAccountScreen())),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _inline(String text, VoidCallback onTap, {bool bold = true}) => GestureDetector(
    onTap: onTap,
    child: Text(
      text,
      style: TextStyle(
        fontSize: 14,
        color: wrongPair || _waitSec > 0 ? (_waitSec > 0 ? amberText : red) : blue,
        fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
        decoration: TextDecoration.underline,
        decorationColor: _waitSec > 0 ? amberText : red,
      ),
    ),
  );
}

// ============================================================================
// P-03 Forgot Password
// ============================================================================

class ForgotPasswordScreen extends StatefulWidget {
  final String email;
  const ForgotPasswordScreen({super.key, this.email = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final email = TextEditingController(text: widget.email);
  String? error, problem;
  bool busy = false, noAccount = false;

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  void _toLogin() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      goTo(context, LoginScreen(email: email.text.trim().toLowerCase()));
    }
  }

  Future<void> _send() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final mail = email.text.trim().toLowerCase();
    setState(() {
      error = _emailRx.hasMatch(mail)
          ? null
          : tr('Enter a valid email, like name@mail.com', 'اكتب إيميل صح، زي name@mail.com');
      problem = null;
      noAccount = false;
    });
    if (error != null) return;
    setState(() => busy = true);
    try {
      await Api.forgotPassword(mail);
      if (mounted) Navigator.of(context).push(MaterialPageRoute(builder: (_) => CheckEmailScreen(email: mail)));
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'EMAIL_NOT_FOUND') {
        setState(() => noAccount = true);
        return;
      }
      setState(
        () => problem = e.status == 429
            ? tr(
                'Too many requests. Try again in ${(e.retryAfterSec / 60).ceil()} min.',
                'طلبات كتير. جرّب تاني بعد ${(e.retryAfterSec / 60).ceil()} دقيقة.',
              )
            : e.friendly,
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// No account has this email: say so, and offer to create one.
  Widget _noAccount() => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF6DB),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFFFE29A), width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('🤔  No GoPlay account with this email', '🤔  مفيش حساب GoPlay بالإيميل ده'),
          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Check the spelling, or create a new account.', 'راجع الإيميل، أو اعمل حساب جديد.'),
          style: TextStyle(fontSize: 14, color: grey, height: 1.4),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateAccountScreen())),
          child: Text(
            tr('Create an account →', 'اعمل حساب ←'),
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: blue),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PhoneWidth(
        child: Column(
          children: [
            _backRow(_toLogin),
            Expanded(
              child: FillScroll(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Center(child: Sticker('assets/icons/ic_key.png', size: 120)),
                    const SizedBox(height: 22),
                    Text(
                      tr('Forgot Password?', 'نسيت كلمة السر؟'),
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        "Don't worry! Enter your email and we'll send you a link to reset your password.",
                        'ولا يهمك! اكتب إيميلك وهنبعتلك لينك تغيّر بيه كلمة السر.',
                      ),
                      style: TextStyle(fontSize: 15, color: grey, height: 1.4),
                    ),
                    const SizedBox(height: 22),
                    if (problem != null) _Banner('⏳', red, const Color(0xFFFDE3E3), [TextSpan(text: problem)]),
                    Field(
                      tr('Email address', 'الإيميل'),
                      email,
                      hint: tr('Enter your registered email', 'اكتب الإيميل اللي عملت بيه الحساب'),
                      keyboard: TextInputType.emailAddress,
                      textDirection: TextDirection.ltr,
                      icon: Icons.mail_outline_rounded,
                      error: error,
                      onChanged: (_) {
                        if (error != null || problem != null || noAccount) {
                          setState(() {
                            error = null;
                            problem = null;
                            noAccount = false;
                          });
                        }
                      },
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: noAccount ? _noAccount() : const SizedBox(width: double.infinity),
                    ),
                    const SizedBox(height: 4),
                    BigButton(tr('Send Reset Link', 'ابعت اللينك'), busy: busy, onTap: _send),
                    const Spacer(),
                    Center(
                      child: _askLine(
                        tr('Remember your password?', 'افتكرت كلمة السر؟'),
                        tr('Log In', 'دخول'),
                        _toLogin,
                      ),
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

// ============================================================================
// P-04 Check Your Email
// ============================================================================

class CheckEmailScreen extends StatefulWidget {
  final String email;
  const CheckEmailScreen({super.key, required this.email});

  @override
  State<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends State<CheckEmailScreen> {
  static const _resendWait = 60;
  int wait = _resendWait;
  Timer? tick;
  bool sending = false;

  @override
  void initState() {
    super.initState();
    _countDown();
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  void _countDown() {
    tick?.cancel();
    setState(() => wait = _resendWait);
    tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => wait--);
      if (wait <= 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    if (sending) return;
    setState(() => sending = true);
    try {
      await Api.forgotPassword(widget.email);
      if (!mounted) return;
      toast(context, tr('Sent again. The old link no longer works.', 'اتبعت تاني. اللينك القديم مبقاش شغال.'));
      _countDown();
    } on ApiError catch (e) {
      if (mounted) {
        toast(
          context,
          e.status == 429
              ? tr(
                  'Too many requests. Try again in ${(e.retryAfterSec / 60).ceil()} min.',
                  'طلبات كتير. جرّب تاني بعد ${(e.retryAfterSec / 60).ceil()} دقيقة.',
                )
              : e.friendly,
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _openMail() async {
    final ok = await PhoneInfo.openEmailApp();
    if (!ok && mounted) {
      toast(
        context,
        tr(
          'No email app on this phone. Open your email on another device.',
          'مفيش أبلكيشن إيميل على التليفون ده. افتح إيميلك من جهاز تاني.',
        ),
      );
    }
  }

  void _toLogin() => goTo(context, LoginScreen(email: widget.email));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PhoneWidth(
        child: Column(
          children: [
            _backRow(() => Navigator.of(context).pop()),
            Expanded(
              child: FillScroll(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                child: Column(
                  children: [
                    const Spacer(),
                    const Sticker('assets/icons/ic_mailbox.png', size: 132),
                    const SizedBox(height: 22),
                    Text(
                      tr('Check Your Email!', 'شوف إيميلك!'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
                    ),
                    const SizedBox(height: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: tr('We sent a password reset link to\n', 'بعتنا لينك تغيير كلمة السر على\n')),
                          TextSpan(
                            text: widget.email,
                            style: const TextStyle(fontWeight: FontWeight.w800, color: navy),
                          ),
                          TextSpan(
                            text: tr(".\nCan't find it? Check your spam folder.", '.\nمش لاقيه؟ بص في الـ Spam.'),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 15, color: grey, height: 1.45),
                    ),
                    const SizedBox(height: 14),
                    Chip2(
                      tr('Link active for 15 minutes', 'اللينك شغال 15 دقيقة'),
                      color: Color(0xFF1B5FA8),
                      background: Color(0xFFE3F0FD),
                      icon: Icons.schedule_rounded,
                    ),
                    const Spacer(flex: 2),
                    BigButton(tr('Open email app', 'افتح الإيميل'), icon: Icons.mail_outline_rounded, onTap: _openMail),
                    const SizedBox(height: 12),
                    BigButton(tr('Back to Log In', 'ارجع للدخول'), outlined: true, onTap: _toLogin),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 36,
                      child: wait > 0
                          ? Center(
                              child: Text(
                                tr("Didn't get it? Resend in ${_mmss(wait)}", 'موصلكش؟ ابعت تاني بعد ${_mmss(wait)}'),
                                style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w600),
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  tr("Didn't get it?", 'موصلكش؟'),
                                  style: TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w600),
                                ),
                                sending
                                    ? const Padding(
                                        padding: EdgeInsetsDirectional.only(start: 10),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                      )
                                    : _Link(tr('Resend', 'ابعت تاني'), _resend),
                              ],
                            ),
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

// ============================================================================
// P-05 Create a new password (opened by the email button: goplay://reset?token=…)
// ============================================================================

class NewPasswordScreen extends StatefulWidget {
  final String token;
  const NewPasswordScreen({super.key, required this.token});

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool hide1 = true, hide2 = true, busy = false, checking = true;
  String? email, problem;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  /// An old or used link shows P-05x at once, before the parent types anything.
  Future<void> _check() async {
    try {
      email = await Api.resetCheck(widget.token);
      if (mounted) setState(() => checking = false);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'RESET_LINK_USED') {
        goTo(context, const LinkExpiredScreen(used: true));
      } else if (e.code == 'RESET_LINK_INVALID' || e.code == 'VALIDATION_ERROR') {
        goTo(context, const LinkExpiredScreen());
      } else {
        setState(() {
          checking = false;
          problem = e.friendly;
        });
      }
    }
  }

  bool get _long => password.text.length >= 8;
  bool get _mixed => _letter.hasMatch(password.text) && _digit.hasMatch(password.text);
  bool get _same => confirm.text.isNotEmpty && confirm.text == password.text;

  Future<void> _save() async {
    if (busy || !(_long && _mixed && _same)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      final mail = await Api.resetPassword(widget.token, password.text);
      await Api.logout(); // the parent logs in again with the new password
      if (mounted) goTo(context, PasswordChangedScreen(email: mail));
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'RESET_LINK_INVALID' || e.code == 'RESET_LINK_USED') {
        goTo(context, LinkExpiredScreen(email: email ?? '', used: e.code == 'RESET_LINK_USED'));
      } else {
        setState(() => problem = e.friendly);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _rule(String text, bool ok) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            ok ? Icons.check_rounded : Icons.close_rounded,
            key: ValueKey(ok),
            size: 19,
            color: ok ? green : const Color(0xFFA9B2BF),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: ok ? green : grey),
        ),
      ],
    ),
  );

  void _toLogin() => goTo(context, LoginScreen(email: email));

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _toLogin();
    },
    child: Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: checking
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    _backRow(
                      _toLogin,
                      end: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.lock_outline_rounded, color: navy),
                      ),
                    ),
                    Expanded(
                      child: FillScroll(
                        padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('Create a new password', 'اعمل كلمة سر جديدة'),
                              style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: navy),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              email == null
                                  ? tr('Make it strong and easy for you to remember.', 'خليها قوية وسهلة تفتكرها.')
                                  : tr(
                                      'For $email. Make it strong and easy for you to remember.',
                                      'لـ $email. خليها قوية وسهلة تفتكرها.',
                                    ),
                              style: const TextStyle(fontSize: 15, color: grey, height: 1.4),
                            ),
                            const SizedBox(height: 22),
                            if (problem != null) _Banner('⚠️', red, const Color(0xFFFDE3E3), [TextSpan(text: problem)]),
                            Field(
                              tr('New password', 'كلمة السر الجديدة'),
                              password,
                              obscure: hide1,
                              onEye: () => setState(() => hide1 = !hide1),
                              textDirection: TextDirection.ltr,
                              onChanged: (_) => setState(() {}),
                            ),
                            PasswordStrength(password),
                            Field(
                              tr('Confirm password', 'أكّد كلمة السر'),
                              confirm,
                              obscure: hide2,
                              onEye: () => setState(() => hide2 = !hide2),
                              textDirection: TextDirection.ltr,
                              onChanged: (_) => setState(() {}),
                            ),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                              child: Column(
                                children: [
                                  _rule(tr('At least 8 characters', '8 حروف على الأقل'), _long),
                                  _rule(tr('Has a letter and a number', 'فيها حرف ورقم'), _mixed),
                                  _rule(tr('Both passwords match', 'الاتنين زي بعض'), _same),
                                ],
                              ),
                            ),
                            const Spacer(),
                            const SizedBox(height: 20),
                            BigButton(
                              tr('Save password', 'احفظ كلمة السر'),
                              busy: busy,
                              onTap: _long && _mixed && _same ? _save : null,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    ),
  );
}

// ============================================================================
// P-05x This link has expired · P-05s Password changed
// ============================================================================

/// A sticker, a title, a line and the buttons at the bottom (P-05x, P-05s).
class _EndScreen extends StatelessWidget {
  final String sticker, title, text;
  final String? small;
  final List<Widget> buttons;
  final VoidCallback onBack;
  final bool backArrow;
  const _EndScreen({
    required this.sticker,
    required this.title,
    required this.text,
    this.small,
    required this.buttons,
    required this.onBack,
    this.backArrow = true,
  });

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) onBack();
    },
    child: Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              if (backArrow) _backRow(onBack) else const SizedBox(height: 58),
              Expanded(
                child: FillScroll(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                  child: Column(
                    children: [
                      const Spacer(),
                      Sticker(sticker, size: 124),
                      const SizedBox(height: 22),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15.5, color: grey, height: 1.45),
                      ),
                      if (small != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          small!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, color: grey),
                        ),
                      ],
                      const Spacer(flex: 2),
                      ...buttons,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class LinkExpiredScreen extends StatelessWidget {
  final String email;

  /// The password was already changed with this link (or a newer link was asked for).
  final bool used;
  const LinkExpiredScreen({super.key, this.email = '', this.used = false});

  @override
  Widget build(BuildContext context) {
    void toLogin() => goTo(context, LoginScreen(email: email.isEmpty ? null : email));
    if (used) {
      return _EndScreen(
        sticker: 'assets/icons/ic_success.png',
        title: tr('This link was already used', 'اللينك ده اتستخدم قبل كده'),
        text: tr(
          'Your password was changed with it.\nLog in with your new password.',
          'كلمة السر اتغيّرت بيه.\nادخل بكلمة السر الجديدة.',
        ),
        small: tr('Asked for a newer link? Use the newest email.', 'طلبت لينك أحدث؟ استخدم آخر إيميل.'),
        onBack: toLogin,
        buttons: [
          BigButton(tr('Log In', 'دخول'), onTap: toLogin),
          const SizedBox(height: 12),
          BigButton(
            tr('Send a new link', 'ابعت لينك جديد'),
            outlined: true,
            onTap: () => Navigator.of(
              context,
            ).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: email)), (_) => false),
          ),
        ],
      );
    }
    return _EndScreen(
      sticker: 'assets/icons/ic_hourglass.png',
      title: tr('This link has expired', 'اللينك ده خلص وقته'),
      text: tr(
        'Reset links work for 15 minutes and only once.\nAsk for a new one.',
        'لينك تغيير كلمة السر شغال 15 دقيقة ومرة واحدة بس.\nاطلب واحد جديد.',
      ),
      onBack: toLogin,
      buttons: [
        BigButton(
          tr('Send a new link', 'ابعت لينك جديد'),
          onTap: () => Navigator.of(context)
              .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: email)), (_) => false),
        ),
        const SizedBox(height: 12),
        BigButton(tr('Back to Log In', 'ارجع للدخول'), outlined: true, onTap: toLogin),
      ],
    );
  }
}

class PasswordChangedScreen extends StatelessWidget {
  final String email;
  const PasswordChangedScreen({super.key, required this.email});

  @override
  Widget build(BuildContext context) {
    void toLogin() => goTo(context, LoginScreen(email: email));
    return _EndScreen(
      sticker: 'assets/icons/ic_success.png',
      title: tr('Password changed', 'كلمة السر اتغيّرت'),
      text: tr('Log in with your new password.', 'ادخل بكلمة السر الجديدة.'),
      small: tr('You were logged out on your other phones.', 'خرجناك من الحساب على تليفوناتك التانية.'),
      backArrow: false, // the reset link is used up
      onBack: toLogin,
      buttons: [BigButton(tr('Log In', 'دخول'), onTap: toLogin)],
    );
  }
}
