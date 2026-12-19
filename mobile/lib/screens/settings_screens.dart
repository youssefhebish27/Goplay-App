// P-25 Settings and the pages it opens:
// P-26 Account (name; email and phone can't change) · P-27 Change password · P-28 Change Parent PIN
// P-30 Manage child (name, disconnect the phone, delete) · P-20 Notifications (the bell) · P-33 Privacy & Terms.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../live.dart';
import '../google_auth.dart';
import '../fun.dart';
import '../lang.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'delete_account_screen.dart';
import 'forgot_pin_screen.dart';
import 'pin_screens.dart';
import 'start_screens.dart';
import 'terms_screen.dart';

Future<T?> _open<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(fadeRoute(page));

// ---------------------------------------------------------------------------
// P-25 Settings tab
// ---------------------------------------------------------------------------

class SettingsTab extends StatelessWidget {
  final Me? me;
  final List<(Child, Device?)> kids;
  final VoidCallback onChanged; // reload Home after a change
  const SettingsTab({super.key, required this.me, required this.kids, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final me = this.me;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Text(
          tr('Settings', 'الإعدادات'),
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 16),
        // the account card → P-26
        PopIn(
          child: Pressable(
            onTap: me == null ? null : () => _open<bool>(context, AccountScreen(me)).then((_) => onChanged()),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF2F80ED), Color(0xFF5B8DEF)]),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white,
                    child: Text(
                      (me?.name.isNotEmpty ?? false) ? me!.name[0].toUpperCase() : '?',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: blue),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          me?.name ?? '',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                        Text(me?.email ?? '', style: const TextStyle(fontSize: 13.5, color: Color(0xE6FFFFFF))),
                        if (me?.phone != null)
                          Text(me!.phone!, style: const TextStyle(fontSize: 13.5, color: Color(0xE6FFFFFF))),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        _Group(tr('Children', 'الأطفال'), [
          for (final (c, d) in kids)
            _Row(
              lead: HeroAvatar(c.character, radius: 22),
              title: c.name,
              sub: d == null ? tr('No phone yet', 'مفيش تليفون لسه') : d.details,
              onTap: () async {
                await _open<bool>(context, ManageChildScreen(c, device: d));
                onChanged();
              },
            ),
          if (kids.isEmpty)
            _Row(
              emoji: '➕',
              title: tr('No children yet', 'مفيش أطفال لسه'),
              sub: tr('Add one from Home', 'ضيف من الرئيسية'),
            ),
        ]),
        _Group(tr('Security', 'الأمان'), [
          if (me?.hasPassword == false)
            _Row(
              icon: 'assets/icons/ic_lock.png',
              title: tr('Add a password', 'اعمل كلمة سر'),
              sub: tr('Your account uses Google only', 'حسابك بيدخل بجوجل بس'),
              onTap: () => _open<void>(context, const ChangePasswordScreen(add: true)).then((_) => onChanged()),
            )
          else
            _Row(
              icon: 'assets/icons/ic_lock.png',
              title: tr('Change password', 'غيّر كلمة السر'),
              sub: tr('Current, then the new one twice', 'الحالية، وبعدين الجديدة مرتين'),
              onTap: () => _open<void>(context, const ChangePasswordScreen()),
            ),
          _Row(
            icon: 'assets/icons/ic_goldkey.png',
            title: tr('Change Parent PIN', 'غيّر الـ PIN'),
            sub: tr('Used to leave Child Mode and reset a phone', 'بيتطلب عشان تخرج من وضع الطفل أو تفصل تليفون'),
            onTap: () => _open<void>(context, const ChangePinScreen()),
          ),
        ]),
        _Group(tr('More', 'تاني'), [
          _Row(
            icon: 'assets/icons/ic_bell.png',
            title: tr('Notifications', 'الإشعارات'),
            sub: tr('Protection, new phones and more', 'الحماية والتليفونات الجديدة وغيرها'),
            onTap: () => _open<void>(context, const NotificationsScreen()),
          ),
          _Row(
            icon: 'assets/icons/ic_privacy.png',
            title: tr('Privacy & Terms', 'الخصوصية والشروط'),
            sub: tr("What we keep and what we don't", 'بنحتفظ بإيه ومش بنحتفظ بإيه'),
            onTap: () => _open<void>(context, const TermsScreen()),
          ),
          _Row(
            icon: 'assets/icons/ic_language.png',
            title: tr('Language', 'اللغة'),
            sub: tr('English', 'العربية'),
            onTap: () => pickLanguage(context),
          ),
        ]),
        _Group('', [
          _Row(
            icon: 'assets/icons/ic_restart.png',
            title: tr('Start over', 'ابدأ من الأول'),
            sub: tr('Log out and see the welcome screens again', 'اخرج من الحساب وشوف شاشات البداية تاني'),
            onTap: () => _startOver(context),
          ),
          _Row(
            icon: 'assets/icons/ic_door.png',
            title: tr('Log out', 'تسجيل خروج'),
            color: red,
            onTap: () async {
              await Api.logout();
              await GoogleAuth.signOut(); // next Google log in asks which account
              if (context.mounted) goTo(context, const WelcomeScreen());
            },
          ),
        ]),
        const SizedBox(height: 12),
        Center(
          child: Text(
            'GoPlay · v1.0',
            style: const TextStyle(color: grey, fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

/// Settings → Language: English or Arabic. The app switches at once (Arabic = right-to-left).
/// The language sheet (Settings, and My hero on the child's side).
Future<void> pickLanguage(BuildContext context) async {
  Widget option(BuildContext ctx, String code, String icon, String title, String sub) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Lang.code == code ? const Color(0xFFE8F1FD) : const Color(0xFFF4F7FB),
      borderRadius: BorderRadius.circular(16),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Image.asset(icon, width: 40, height: 40, cacheWidth: 120),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w900, color: navy, fontSize: 17),
        ),
        subtitle: Text(sub, style: const TextStyle(color: grey)),
        trailing: Icon(
          Lang.code == code ? Icons.check_circle : Icons.radio_button_unchecked,
          color: Lang.code == code ? blue : const Color(0xFFC9D0DA),
        ),
        onTap: () => Navigator.of(ctx).pop(code),
      ),
    ),
  );
  final code = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Language', 'اللغة'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
            ),
            const SizedBox(height: 14),
            option(ctx, 'en', 'assets/icons/lang_en.png', 'English', 'الإنجليزية'),
            option(ctx, 'ar', 'assets/icons/lang_ar.png', 'العربية', 'Arabic'),
          ],
        ),
      ),
    ),
  );
  if (code == null || code == Lang.code) return;
  HapticFeedback.selectionClick();
  await Lang.set(code);
  // the account remembers it too (a new phone opens in the same language after log in)
  unawaited(Api.updateMe(language: code.toUpperCase()).then((_) {}, onError: (_) {}));
}

/// Settings → Start over: logs out and the app opens like the first time (language, then the intro).
/// The account and the children stay on the server; log in again to get them back.
Future<void> _startOver(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Start over?', 'تبدأ من الأول؟')),
      content: Text(
        tr(
          "You'll be logged out and the app opens like new. Your account and children are kept: log in again to see them.",
          'هتخرج من الحساب والأبلكيشن هيفتح كأنه جديد. حسابك وأطفالك محفوظين: ادخل تاني وهتلاقيهم.',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel', 'إلغاء'))),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            tr('Start over', 'ابدأ من الأول'),
            style: const TextStyle(color: red, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
  if (ok != true) return;
  await Api.logout();
  await GoogleAuth.signOut();
  for (final k in ['onboarded', 'lang', 'childModeNow']) {
    await Store.remove(k);
  }
  if (context.mounted) goTo(context, const LanguageScreen());
}

class _Group extends StatelessWidget {
  final String title;
  final List<Widget> rows;
  const _Group(this.title, this.rows);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(fontSize: 12.5, letterSpacing: 1, fontWeight: FontWeight.w900, color: grey),
            ),
          ),
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: 1, indent: 72, color: line), r],
            ],
          ),
        ),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  final String emoji, title;
  final String? sub, icon; // icon: one of our sticker pictures (assets/icons), shown instead of the emoji
  final Widget? lead; // e.g. the child's hero
  final VoidCallback? onTap;
  final Color? color;
  const _Row({this.emoji = '', required this.title, this.sub, this.icon, this.lead, this.onTap, this.color});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Row(
        children: [
          if (lead != null)
            SizedBox(width: 44, height: 44, child: lead)
          else if (icon != null)
            Image.asset(icon!, width: 44, height: 44, cacheWidth: 132)
          else
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFEFF4FB), borderRadius: BorderRadius.circular(14)),
              child: Text(emoji, style: const TextStyle(fontSize: 21)),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color ?? navy),
                ),
                if (sub != null)
                  Text(
                    sub!,
                    style: const TextStyle(fontSize: 13, color: grey, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
          if (onTap != null) const Icon(Icons.chevron_right_rounded, color: grey),
        ],
      ),
    ),
  );
}

/// White page with a TopBar and a scrolling body, plus an optional bottom button.
class _Page extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final Widget? bottom;
  const _Page(this.title, this.children, {this.bottom});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PhoneWidth(
        child: Column(
          children: [
            TopBar(title, onBack: () => Navigator.of(context).pop()),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 20), children: children),
            ),
            if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 16), child: bottom),
          ],
        ),
      ),
    ),
  );
}

InputDecoration _field(String label, {String? error, Widget? suffix, bool locked = false}) => InputDecoration(
  labelText: label,
  errorText: error,
  filled: true,
  fillColor: locked ? const Color(0xFFF1F4F8) : Colors.white,
  suffixIcon: suffix ?? (locked ? const Icon(Icons.lock_outline_rounded, color: grey) : null),
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
);

// ---------------------------------------------------------------------------
// P-26 Account
// ---------------------------------------------------------------------------

class AccountScreen extends StatefulWidget {
  final Me me;
  const AccountScreen(this.me, {super.key});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late final name = TextEditingController(text: widget.me.name);
  late final phone = TextEditingController(text: widget.me.phone ?? '');
  String? error, phoneError;
  bool busy = false;

  /// Egyptian mobile: 11 digits, 010 / 011 / 012 / 015 (the same rule as the server).
  static final _egypt = RegExp(r'^01[0125]\d{8}$');

  Future<void> _save() async {
    final n = name.text.trim();
    final p = phone.text.replaceAll(RegExp(r'[\s-]'), '');
    setState(() {
      error = n.length < 2 ? tr('At least 2 letters', 'حرفين على الأقل') : null;
      phoneError = p.isEmpty && widget.me.phone == null
          ? null
          : !_egypt.hasMatch(p)
          ? tr('Use an Egyptian mobile like 01012345678', 'اكتب رقم موبايل مصري زي 01012345678')
          : null;
    });
    if (error != null || phoneError != null) return;
    final nameChanged = n != widget.me.name, phoneChanged = p.isNotEmpty && p != widget.me.phone;
    if (!nameChanged && !phoneChanged) return Navigator.of(context).pop(false);
    setState(() => busy = true);
    try {
      if (nameChanged) await Api.updateName(n);
      if (phoneChanged) await Api.updateMe(phone: p);
      if (!mounted) return;
      toast(context, tr('Saved ✓', 'اتحفظ ✓'), above: 16);
      Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          if (e.code == 'PHONE_EXISTS' || e.code == 'VALIDATION_ERROR') {
            phoneError = e.code == 'PHONE_EXISTS'
                ? tr('Another account already uses this number', 'الرقم ده مستخدم في حساب تاني')
                : e.friendly;
          } else {
            error = e.friendly;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return _Page(tr('Your account', 'حسابك'), [
      Center(
        child: PopIn(
          child: CircleAvatar(
            radius: 46,
            backgroundColor: const Color(0xFFE3F0FD),
            child: Text(
              me.name.isNotEmpty ? me.name[0].toUpperCase() : '?',
              style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: blue),
            ),
          ),
        ),
      ),
      const SizedBox(height: 22),
      TextField(
        controller: name,
        maxLength: 100,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => error == null ? null : setState(() => error = null),
        decoration: _field(tr('Your name', 'اسمك'), error: error).copyWith(counterText: ''),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: TextEditingController(text: me.email),
        enabled: false,
        decoration: _field(tr('Email', 'الإيميل'), locked: true),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: phone,
        keyboardType: TextInputType.phone,
        maxLength: 11,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => phoneError == null ? null : setState(() => phoneError = null),
        decoration: _field(
          tr('Your phone number', 'رقم تليفونك'),
          error: phoneError,
        ).copyWith(counterText: '', hintText: '01012345678'),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFFEFF4FB), borderRadius: BorderRadius.circular(16)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('📞', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                tr(
                  "Your children's phones call this number with the Call ${known(me.kidsCallMe ?? 'Mum')} button, even when locked. The email can't be changed.",
                  'تليفونات أطفالك بتتصل بالرقم ده من زرار كلّم ${known(me.kidsCallMe ?? 'ماما')}، حتى وهي مقفولة. الإيميل مينفعش يتغيّر.',
                ),
                style: const TextStyle(fontSize: 13.5, color: navy, height: 1.35, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 26),
      Center(
        child: TextButton.icon(
          onPressed: () => Navigator.of(context).push(fadeRoute<void>(const DeleteAccountScreen())),
          icon: const Icon(Icons.delete_outline_rounded, color: red, size: 20),
          label: Text(
            tr('Delete my account', 'امسح حسابي'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: red),
          ),
        ),
      ),
    ], bottom: BigButton(tr('Save', 'احفظ'), busy: busy, onTap: busy ? null : _save));
  }
}

// ---------------------------------------------------------------------------
// P-27 Change password
// ---------------------------------------------------------------------------

/// [add]: an account made with Google has no password yet. No "current password": the same Google account
/// confirms it's them, then the new password twice.
class ChangePasswordScreen extends StatefulWidget {
  final bool add;
  const ChangePasswordScreen({super.key, this.add = false});
  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final current = TextEditingController(), next = TextEditingController(), again = TextEditingController();
  Map<String, String> errors = {};
  bool busy = false, show = false;

  Future<void> _save() async {
    final e = <String, String>{};
    final add = widget.add;
    if (!add && current.text.isEmpty) e['current'] = tr('Type your current password', 'اكتب كلمة السر الحالية');
    if (next.text.length < 8 || !RegExp(r'[a-zA-Z]').hasMatch(next.text) || !RegExp(r'\d').hasMatch(next.text)) {
      e['next'] = tr('8+ characters with letters and numbers', '8 حروف أو أكتر، فيها حروف وأرقام');
    } else if (!add && next.text == current.text) {
      e['next'] = tr('Use a new password', 'اختار كلمة سر جديدة');
    }
    if (again.text != next.text) e['again'] = tr("The passwords don't match", 'كلمتين السر مش زي بعض');
    setState(() => errors = e);
    if (e.isNotEmpty) return;
    setState(() => busy = true);
    try {
      if (add) {
        final g = await GoogleAuth.idToken(); // the same Google account confirms it's them
        if (g == null) return setState(() => busy = false); // closed Google's window
        await Api.addPassword(next.text, g);
      } else {
        await Api.changePassword(current.text, next.text);
      }
      HapticFeedback.lightImpact();
      if (!mounted) return;
      toast(
        context,
        add
            ? tr('Password added ✓ You can log in with your email too.', 'كلمة السر اتعملت ✓ تقدر تدخل بالإيميل كمان.')
            : tr('Password changed ✓ Other phones are logged out.', 'كلمة السر اتغيّرت ✓ الأجهزة التانية خرجت.'),
        above: 16,
      );
      Navigator.of(context).pop();
    } on ApiError catch (x) {
      if (!mounted) return;
      setState(() {
        busy = false;
        errors = switch (x.code) {
          'WRONG_PASSWORD' => {'current': tr('The current password is wrong', 'كلمة السر الحالية غلط')},
          'NO_PASSWORD' => {'current': tr('This account logs in with Google', 'الحساب ده بيدخل بجوجل')},
          'GOOGLE_MISMATCH' => {
            'next': tr('Use the Google account you log in to GoPlay with', 'استخدم حساب جوجل اللي بتدخل بيه GoPlay'),
          },
          'HAS_PASSWORD' => {'next': tr('This account already has a password', 'الحساب ده عنده كلمة سر بالفعل')},
          _ => {'next': x.friendly},
        };
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          errors = {'next': tr("Google didn't answer. Try again.", 'جوجل مردش. جرّب تاني.')};
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final eye = IconButton(
      icon: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: grey),
      onPressed: () => setState(() => show = !show),
    );
    Widget box(TextEditingController c, String label, String key) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        obscureText: !show,
        onChanged: (_) => errors.containsKey(key) ? setState(() => errors = {...errors}..remove(key)) : null,
        decoration: _field(label, error: errors[key], suffix: eye),
      ),
    );
    final add = widget.add;
    return _Page(add ? tr('Add a password', 'اعمل كلمة سر') : tr('Change password', 'غيّر كلمة السر'), [
      const Center(child: Sticker('assets/icons/ic_lock.png', size: 104)),
      const SizedBox(height: 10),
      Text(
        add ? tr('Add a password', 'اعمل كلمة سر') : tr('Keep your account safe', 'خلّي حسابك في أمان'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 4),
      Text(
        add
            ? tr(
                'Log in with your email too, and get back in if you forget your PIN. Google confirms it\'s you when you save.',
                'تقدر تدخل بالإيميل كمان، وترجع لو نسيت الـ PIN. جوجل هيأكّد إنه انت لما تحفظ.',
              )
            : tr('Other phones will be logged out.', 'الأجهزة التانية هتخرج من الحساب.'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w600, height: 1.35),
      ),
      const SizedBox(height: 20),
      if (!add) ...[box(current, tr('Current password', 'كلمة السر الحالية'), 'current'), const SizedBox(height: 6)],
      box(next, tr('New password', 'كلمة السر الجديدة'), 'next'),
      PasswordStrength(next),
      box(again, tr('New password again', 'كلمة السر الجديدة تاني'), 'again'),
      Text(
        tr('At least 8 characters, with letters and numbers.', '8 حروف على الأقل، فيها حروف وأرقام.'),
        style: const TextStyle(color: grey, fontSize: 13.5),
      ),
    ], bottom: BigButton(tr('Save', 'احفظ'), busy: busy, onTap: busy ? null : _save));
  }
}

// ---------------------------------------------------------------------------
// P-28 Change Parent PIN: the current PIN is checked by the server first → then the new PIN → the same PIN
// again → "Your PIN is updated!". A page for each step; Back goes one step back.
// ---------------------------------------------------------------------------

class ChangePinScreen extends StatefulWidget {
  final int startAt; // only the tests open another step than the first
  const ChangePinScreen({super.key, this.startAt = 0});
  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  late int step = widget.startAt; // 0 current · 1 new · 2 confirm · 3 updated
  String pin = '', current = '', fresh = '';
  bool wrong = false, busy = false;
  String? message;
  DateTime? lockedUntil; // 3 wrong tries: wait a minute (the server's rule)
  Timer? tick;

  int get _wait => lockedUntil == null ? 0 : lockedUntil!.difference(DateTime.now()).inSeconds.clamp(0, 9999);

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  (String title, String text) get _words => switch (step) {
    0 => (
      tr('Enter your current PIN', 'اكتب الـ PIN الحالي'),
      tr("First, let's make sure it's you.", 'الأول نتأكد إن ده إنت.'),
    ),
    1 => (
      tr('Create a new PIN', 'اختار PIN جديد'),
      tr("4 digits your kids can't guess.", '4 أرقام ولادك ميعرفوش يخمّنوهم.'),
    ),
    _ => (
      tr('Confirm your new PIN', 'أكّد الـ PIN الجديد'),
      tr('Type the same 4 digits again.', 'اكتب نفس الـ 4 أرقام تاني.'),
    ),
  };

  void _digit(String d) {
    if (pin.length >= 4 || wrong || busy || _wait > 0) return;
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

  void _go(int to) => setState(() {
    step = to;
    pin = '';
    busy = wrong = false;
    message = null;
  });

  void _back() => step == 2 ? _go(1) : Navigator.of(context).pop();

  /// Red dots for a moment, then the dots clear and the parent types again on the same step.
  void _fail(String text) {
    HapticFeedback.heavyImpact();
    setState(() {
      busy = false;
      wrong = true;
      message = text;
    });
    Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() {
        wrong = false;
        pin = '';
      });
    });
  }

  void _lock(int sec) {
    HapticFeedback.heavyImpact();
    setState(() {
      busy = false;
      pin = '';
      lockedUntil = DateTime.now().add(Duration(seconds: sec));
    });
    tick?.cancel();
    tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        if (_wait == 0) {
          t.cancel();
          lockedUntil = null;
        }
      });
    });
  }

  Future<void> _full() async {
    switch (step) {
      case 0: // the server checks it now, so a wrong PIN is said here and not at the end
        setState(() => busy = true);
        try {
          await Api.verifyPin(pin);
          current = pin;
          if (mounted) _go(1);
        } on ApiError catch (e) {
          if (!mounted) return;
          if (e.code == 'PIN_LOCKED') return _lock(e.retryAfterSec);
          _fail(
            e.code == 'PIN_WRONG'
                ? tr("That's not your current PIN. Try again.", 'ده مش الـ PIN الحالي. جرّب تاني.')
                : e.friendly,
          );
        }
      case 1:
        if (isWeakPin(pin)) return _fail(tr('Choose a PIN that is harder to guess', 'اختار رقم صعب حد يخمّنه'));
        if (pin == current) {
          return _fail(tr('This is your current PIN. Choose a new one.', 'ده الـ PIN الحالي. اختار واحد جديد.'));
        }
        fresh = pin;
        _go(2);
      case 2:
        if (pin != fresh) return _fail(tr("The PINs don't match. Type it again.", 'الرقمين مش زي بعض. اكتبه تاني.'));
        setState(() => busy = true);
        try {
          await Api.changePin(current, fresh);
          HapticFeedback.lightImpact();
          if (mounted) _go(3);
        } on ApiError catch (e) {
          if (!mounted) return;
          if (e.code == 'WRONG_PIN') _go(0); // changed from another phone meanwhile
          _fail(e.code == 'WRONG_PIN' ? tr('The current PIN is wrong', 'الـ PIN الحالي غلط') : e.friendly);
        }
    }
  }

  Future<void> _forgot() async {
    final ok = await Navigator.of(context).push<bool>(fadeRoute(const ForgotPinScreen()));
    if (ok == true && mounted) _go(3);
  }

  Widget _updated() => FillScroll(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
    child: Column(
      children: [
        const Spacer(),
        const PopIn(child: Sticker('assets/icons/ic_success.png', size: 130)),
        const SizedBox(height: 18),
        Text(
          tr('Your PIN is updated!', 'الـ PIN اتغيّر!'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            "Use the new PIN from now on, here and on your child's phone. The old one doesn't work any more.",
            'من دلوقتي استخدم الـ PIN الجديد، هنا وعلى تليفون طفلك. القديم مبقاش شغال.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15.5, color: grey, height: 1.4),
        ),
        const Spacer(flex: 2),
        BigButton(tr('Done', 'تمام'), onTap: () => Navigator.of(context).pop()),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final sideways = size.width > size.height; // phone or tablet on its side: words left, number pad right
    return PopScope(
      canPop: step != 2, // Android Back on "Confirm" goes to "Create a new PIN", like the arrow
      onPopInvokedWithResult: (didPop, _) => didPop || busy ? null : _go(1),
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            maxWidth: sideways && step < 3 ? 1000 : 560,
            child: step == 3
                ? _updated()
                : Column(
                    children: [
                      TopBar(tr('Change Parent PIN', 'غيّر الـ PIN'), onBack: busy ? () {} : _back),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          child: KeyedSubtree(key: ValueKey(step), child: _page(sideways)),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _page(bool sideways) {
    final (title, text) = _words;
    final note = _wait > 0
        ? tr('Too many wrong tries. Wait $_wait s.', 'محاولات كتير غلط. استنى $_wait ثانية.')
        : message ?? '';
    final header = <Widget>[
      Sticker(step == 0 ? 'assets/icons/ic_lock.png' : 'assets/icons/ic_goldkey.png', size: 96),
      const SizedBox(height: 12),
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 6),
      Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14.5, color: grey, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 22),
      PinDots(pin.length, wrong: wrong, busy: busy),
      SizedBox(
        height: 44,
        child: Center(
          child: Text(
            note,
            textAlign: TextAlign.center,
            style: const TextStyle(color: red, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ];
    final pad = <Widget>[
      PinPad(onDigit: _digit, onDelete: _delete), // typing waits while busy (the dots bounce)
      if (step == 0)
        TextButton(
          onPressed: busy ? null : _forgot,
          child: Text(
            tr('Forgot your PIN?', 'نسيت الـ PIN؟'),
            style: const TextStyle(fontWeight: FontWeight.w800, color: blue),
          ),
        )
      else
        const SizedBox(height: 48), // the number pad stays in the same place on every step
    ];
    return FillScroll(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: sideways
          ? Row(
              children: [
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: header),
                ),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: pad),
                ),
              ],
            )
          : Column(children: [const Spacer(), ...header, const Spacer(), ...pad]),
    );
  }
}

// ---------------------------------------------------------------------------
// P-30 Manage child
// ---------------------------------------------------------------------------

class ManageChildScreen extends StatefulWidget {
  final Child child;
  final Device? device;
  const ManageChildScreen(this.child, {super.key, this.device});
  @override
  State<ManageChildScreen> createState() => _ManageChildScreenState();
}

class _ManageChildScreenState extends State<ManageChildScreen> {
  late final name = TextEditingController(text: widget.child.name);
  late Device? device = widget.device;
  bool busy = false;
  String? error;

  String get first => widget.child.name.split(' ').first;

  Future<void> _saveName() async {
    final n = name.text.trim();
    if (!RegExp(r"^[\p{L} '-]{2,20}$", unicode: true).hasMatch(n)) {
      return setState(() => error = tr('Use 2–20 letters', 'استخدم من 2 لـ 20 حرف'));
    }
    setState(() => busy = true);
    try {
      await Api.updateChild(widget.child.id, {'name': n});
      if (!mounted) return;
      toast(context, tr('Saved ✓', 'اتحفظ ✓'), above: 16);
      Navigator.of(context).pop(false);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.friendly;
        });
      }
    }
  }

  /// A bottom sheet that says exactly what happens; the red button does it.
  Future<bool> _sure(String title, String text, String button) async =>
      await showModalBottomSheet<bool>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: navy),
                ),
                const SizedBox(height: 8),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, color: grey, height: 1.4),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: red,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () => Navigator.pop(c, true),
                    child: Text(button, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900)),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(tr('Cancel', 'إلغاء'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ) ==
      true;

  Future<void> _disconnect() async {
    final d = device;
    if (d == null) return;
    if (!await _sure(
      tr("Disconnect $first's phone?", 'تفصل تليفون $first؟'),
      tr(
        "The lock stops on ${d.details}. You can connect it again with a new code.",
        'القفل هيقف على ${d.details}. تقدر تربطه تاني بكود جديد.',
      ),
      tr('Disconnect', 'افصل'),
    )) {
      return;
    }
    setState(() => busy = true);
    try {
      await Api.unpairDevice(d.id);
      if (!mounted) return;
      setState(() {
        device = null;
        busy = false;
      });
      toast(context, tr("$first's phone is disconnected", 'تليفون $first اتفصل'), above: 16);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, e.friendly, error: true, above: 16);
      }
    }
  }

  Future<void> _delete() async {
    if (!await _sure(
      tr('Delete $first?', 'تمسح $first؟'),
      tr(
        "$first's profile, limits, schedules and phone link are deleted for good. This can't be undone.",
        'بروفايل $first وحدوده ومواعيده وربط التليفون هيتمسحوا خالص. مينفعش ترجع فيها.',
      ),
      tr('Delete $first', 'امسح $first'),
    )) {
      return;
    }
    setState(() => busy = true);
    try {
      await Api.deleteChild(widget.child.id);
      if (!mounted) return;
      toast(context, tr('$first was deleted', '$first اتمسح'), above: 16);
      Navigator.of(context).pop(true); // true = gone
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, e.friendly, error: true, above: 16);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = device;
    return _Page(tr('Manage $first', 'إدارة $first'), [
      Center(child: PopIn(child: HeroAvatar(widget.child.character, radius: 48))),
      const SizedBox(height: 18),
      TextField(
        controller: name,
        maxLength: 20,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => error == null ? null : setState(() => error = null),
        decoration: _field(tr("Child's name", 'اسم الطفل'), error: error).copyWith(counterText: ''),
      ),
      const SizedBox(height: 10),
      BigButton(tr('Save name', 'احفظ الاسم'), busy: busy, onTap: busy ? null : _saveName),
      const SizedBox(height: 22),
      _Group(tr('Phone', 'التليفون'), [
        if (d == null)
          _Row(emoji: '📵', title: tr('No phone connected', 'مفيش تليفون مربوط'))
        else ...[
          _Row(
            emoji: '📱',
            title: d.details,
            sub: d.protectionOk ? tr('Protected ✓', 'محمي ✓') : tr('Protection is off', 'الحماية مقفولة'),
          ),
          _Row(
            emoji: '🔌',
            title: tr('Disconnect this phone', 'افصل التليفون ده'),
            color: red,
            onTap: busy ? null : _disconnect,
          ),
        ],
      ]),
      _Group(tr('Danger zone', 'خطر'), [
        _Row(emoji: '🗑️', title: tr('Delete $first', 'امسح $first'), color: red, onTap: busy ? null : _delete),
      ]),
    ]);
  }
}

// ---------------------------------------------------------------------------
// P-20 Notifications
// ---------------------------------------------------------------------------

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with LiveReload {
  List<Notice>? list;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
    listenLive(_load);
  }

  Future<void> _load() async {
    try {
      final l = await Api.notifications();
      if (mounted) setState(() => list = l);
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.friendly);
    }
  }

  Future<void> _readAll() async {
    final l = list;
    if (l == null) return;
    setState(() => list = [for (final n in l) n.read ? n : Notice.fromJson(_json(n, read: true))]);
    try {
      await Api.markAllRead();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
      _load();
    }
  }

  Future<void> _open(Notice n) async {
    if (n.read) return;
    setState(() => list = [for (final x in list!) x.id == n.id ? Notice.fromJson(_json(x, read: true)) : x]);
    unawaited(Api.markRead(n.id).catchError((_) {}));
  }

  Future<void> _delete(Notice n) async {
    setState(
      () => list = [
        for (final x in list!)
          if (x.id != n.id) x,
      ],
    );
    try {
      await Api.deleteNotice(n.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: navy,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            content: Text(tr('Moved to Recently deleted', 'اتنقل لـ "اتمسح مؤخرًا"')),
            action: SnackBarAction(
              label: tr('Undo', 'رجّعه'),
              textColor: const Color(0xFFFFD43B),
              onPressed: () async {
                await Api.restoreNotice(n.id).catchError((_) {});
                _load();
              },
            ),
          ),
        );
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
      _load();
    }
  }

  static Map<String, dynamic> _json(Notice n, {bool? read}) => {
    'id': n.id,
    'type': n.type,
    'data': n.data,
    'createdAt': n.at.toUtc().toIso8601String(),
    'deletedAt': n.deletedAt?.toUtc().toIso8601String(),
    'readAt': (read ?? n.read) ? DateTime.now().toUtc().toIso8601String() : null,
  };

  @override
  Widget build(BuildContext context) {
    final l = list;
    final unread = l?.where((n) => !n.read).length ?? 0;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(tr('Notifications', 'الإشعارات'), onBack: () => Navigator.of(context).pop()),
              Expanded(
                child: l == null
                    ? Center(child: error == null ? const CircularProgressIndicator() : Text(error!))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                          children: [
                            if (l.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        unread == 0 ? tr('All read', 'كله مقروء') : tr('$unread new', '$unread جديد'),
                                        style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    if (unread > 0)
                                      TextButton.icon(
                                        onPressed: _readAll,
                                        icon: const Icon(Icons.done_all_rounded, size: 19),
                                        label: Text(
                                          tr('Mark all as read', 'علّم الكل مقروء'),
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            if (l.isEmpty) ..._empty(),
                            for (final (i, n) in l.indexed)
                              PopIn(
                                key: ValueKey(n.id),
                                delay: 40 * (i < 10 ? i : 10),
                                child: Dismissible(
                                  key: ValueKey('d-${n.id}'),
                                  direction: DismissDirection.endToStart,
                                  onDismissed: (_) => _delete(n),
                                  background: _swipeBg(),
                                  child: NoticeCard(n, onTap: () => _open(n)),
                                ),
                              ),
                            if (l.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2, bottom: 6),
                                child: Text(
                                  tr('Swipe left to delete.', 'اسحب لليسار عشان تمسح.'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12.5, color: grey),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Pressable(
                              onTap: () =>
                                  Navigator.of(context)
                                      .push(fadeRoute<void>(const DeletedNoticesScreen()))
                                      .then((_) => _load()),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                                child: Row(
                                  children: [
                                    const Icon(Icons.restore_from_trash_rounded, color: grey),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tr('Recently deleted', 'اتمسح مؤخرًا'),
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: navy,
                                            ),
                                          ),
                                          Text(
                                            tr('Kept for 7 days, then removed.', 'بيفضل 7 أيام وبعدين يتمسح.'),
                                            style: const TextStyle(fontSize: 12.5, color: grey),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, color: grey),
                                  ],
                                ),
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

  List<Widget> _empty() => [
    const SizedBox(height: 90),
    const Center(
      child: Bob(child: Text('🔔', style: TextStyle(fontSize: 64))),
    ),
    const SizedBox(height: 12),
    Center(
      child: Text(
        tr('All quiet', 'مفيش جديد'),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
      ),
    ),
    const SizedBox(height: 4),
    Center(
      child: Text(
        tr("We'll tell you when something happens.", 'هنقولك لما يحصل حاجة.'),
        style: const TextStyle(color: grey),
      ),
    ),
    const SizedBox(height: 90),
  ];

  static Widget _swipeBg() => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 22),
    alignment: AlignmentDirectional.centerEnd,
    decoration: BoxDecoration(color: const Color(0xFFFFE3E1), borderRadius: BorderRadius.circular(20)),
    child: const Icon(Icons.delete_outline_rounded, color: red, size: 26),
  );
}

/// One notification: emoji, title, a line, how long ago. Unread ones have a coloured border and a dot.
class NoticeCard extends StatelessWidget {
  final Notice n;
  final VoidCallback? onTap;
  final Widget? end;
  const NoticeCard(this.n, {super.key, this.onTap, this.end});

  static (String, String, String) text(Notice n) {
    final who = ((n.data['childName'] as String?) ?? '').split(' ').first;
    return switch (n.type) {
      'PROTECTION_OFF' => (
        '⚠️',
        tr("$who's protection is off", 'حماية $who اتقفلت'),
        switch (((n.data['missing'] as List?) ?? const []).map((k) => _permission('$k')).join(tr(', ', '، '))) {
          '' => tr(
            'A permission was turned off on the phone. Turn it on again from the phone.',
            'في إذن اتقفل على التليفون. شغّله تاني من التليفون.',
          ),
          final off => tr(
            'Turned off on the phone: $off. Turn it on again from the phone.',
            'اتقفل على التليفون: $off. شغّله تاني من التليفون.',
          ),
        },
      ),
      'PROTECTION_ON' => (
        '🛡️',
        tr("$who's phone is protected", 'تليفون $who محمي'),
        tr('All permissions are on.', 'كل الأذونات شغالة.'),
      ),
      'DEVICE_CONNECTED' => (
        '📱',
        tr("$who's phone is connected", 'تليفون $who اتربط'),
        (n.data['model'] as String?) ?? '',
      ),
      'DEVICE_DISCONNECTED' => (
        '📴',
        tr("$who's phone was disconnected", 'تليفون $who اتفصل'),
        tr(
          'Disconnected on the phone with your PIN. Connect it again from Home.',
          'اتفصل من التليفون بالـ PIN بتاعك. اربطه تاني من الرئيسية.',
        ),
      ),
      _ => ('🔔', n.type, ''),
    };
  }

  static String _permission(String key) => switch (key) {
    'accessibility' => tr('Accessibility', 'إمكانية الوصول'),
    'usage' => tr('Usage access', 'الوصول للاستخدام'),
    'overlay' => tr('Display over other apps', 'الظهور فوق التطبيقات'),
    'notifications' => tr('Notifications', 'الإشعارات'),
    'admin' => tr('Device admin', 'مشرف الجهاز'),
    _ => tr('a permission', 'إذن'),
  };

  static String ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return tr('now', 'دلوقتي');
    if (d.inHours < 1) return tr('${d.inMinutes} min ago', 'من ${d.inMinutes} دقيقة');
    if (d.inDays < 1) return tr('${d.inHours} h ago', 'من ${d.inHours} ساعة');
    return tr('${d.inDays} d ago', 'من ${d.inDays} يوم');
  }

  @override
  Widget build(BuildContext context) {
    final (emoji, title, sub) = text(n);
    final alert = n.type == 'PROTECTION_OFF';
    final fresh = !n.read && n.deletedAt == null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: alert && fresh ? const Color(0xFFFFF1F0) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: fresh ? (alert ? red : blue) : Colors.transparent, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 26)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900, color: navy),
                  ),
                  if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 13.5, color: grey, height: 1.3)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  ago(n.at),
                  style: const TextStyle(fontSize: 12, color: grey, fontWeight: FontWeight.w700),
                ),
                if (fresh) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(color: alert ? red : blue, shape: BoxShape.circle),
                  ),
                ],
                ?end,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Recently deleted: restore a notification within 7 days, or empty the list now.
class DeletedNoticesScreen extends StatefulWidget {
  const DeletedNoticesScreen({super.key});
  @override
  State<DeletedNoticesScreen> createState() => _DeletedNoticesScreenState();
}

class _DeletedNoticesScreenState extends State<DeletedNoticesScreen> {
  List<Notice>? list;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final l = await Api.notifications(deleted: true);
      if (mounted) setState(() => list = l);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
    }
  }

  Future<void> _restore(Notice n) async {
    setState(
      () => list = [
        for (final x in list!)
          if (x.id != n.id) x,
      ],
    );
    try {
      await Api.restoreNotice(n.id);
      if (mounted) toast(context, tr('Restored ✓', 'رجع ✓'), info: true, above: 16);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
      _load();
    }
  }

  Future<void> _empty() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Delete all for good?', 'تمسحهم كلهم نهائي؟')),
        content: Text(tr("They can't be brought back.", 'مش هينفع ترجّعهم تاني.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel', 'إلغاء'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              tr('Delete', 'امسح'),
              style: const TextStyle(color: red, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => busy = true);
    try {
      await Api.emptyDeleted();
      if (mounted) setState(() => list = []);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _left(Notice n) {
    final days = 7 - DateTime.now().difference(n.deletedAt ?? DateTime.now()).inDays;
    return days <= 1 ? tr('Removed tomorrow', 'هيتمسح بكرة') : tr('$days days left', 'فاضل $days أيام');
  }

  @override
  Widget build(BuildContext context) {
    final l = list;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(
                tr('Recently deleted', 'اتمسح مؤخرًا'),
                end: (l?.isNotEmpty ?? false)
                    ? TextButton(
                        onPressed: busy ? null : _empty,
                        child: Text(
                          tr('Empty', 'فضّي'),
                          style: const TextStyle(color: red, fontWeight: FontWeight.w800),
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: l == null
                    ? const Center(child: CircularProgressIndicator())
                    : l.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('🗑️', style: TextStyle(fontSize: 56)),
                            const SizedBox(height: 10),
                            Text(
                              tr('Nothing here', 'مفيش حاجة هنا'),
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: navy),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tr(
                                'Deleted notifications stay here for 7 days.',
                                'الإشعارات اللي بتتمسح بتفضل هنا 7 أيام.',
                              ),
                              style: const TextStyle(color: grey),
                            ),
                          ],
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                        children: [
                          for (final n in l)
                            NoticeCard(
                              n,
                              end: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(_left(n), style: const TextStyle(fontSize: 11.5, color: grey)),
                                    const SizedBox(height: 4),
                                    GestureDetector(
                                      onTap: () => _restore(n),
                                      child: Text(
                                        tr('Restore', 'رجّعه'),
                                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: blue),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
