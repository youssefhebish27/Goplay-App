// Chapter 9 — Child Mode on the parent's phone (the child has no phone of his own):
// P-12 (Connect → This phone) → C-04c Child Hub — Child Mode → lock / Android back → C-20 Parent PIN → P-13 Home.
// No locking and no time limit in Child Mode (BR-22). The child gets the same home as on their own phone
// (ChildReadyScreen.childMode: hero, My hero, tabs), plus a 🔒 Parent button that asks for the PIN.
import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'child_hub_screen.dart';
import 'forgot_pin_screen.dart';
import 'hero_screen.dart';
import '../api.dart';
import '../fun.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_screen.dart';
import '../lang.dart';

/// Who uses the phone in Child Mode.
class ChildModeKid {
  final String childId, name, callMe;
  final String? character; // null until the child picks his hero
  const ChildModeKid({required this.childId, required this.name, required this.character, required this.callMe});

  ChildModeKid withCharacter(String c) => ChildModeKid(childId: childId, name: name, character: c, callMe: callMe);

  /// Remembered while Child Mode is on, so closing the app doesn't open the parent's Home.
  Future<void> save() => Store.set(
    'childModeNow',
    jsonEncode({'childId': childId, 'name': name, 'character': character, 'callMe': callMe}),
  );
  static Future<void> clear() => Store.remove('childModeNow');
  static Future<ChildModeKid?> saved() async {
    try {
      final raw = await Store.get('childModeNow');
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return ChildModeKid(
        childId: j['childId'] as String,
        name: j['name'] as String,
        character: j['character'] as String?,
        callMe: j['callMe'] as String? ?? 'Mum',
      );
    } catch (_) {
      return null;
    }
  }
}

/// Child Mode starts with "Pick your hero" the first time: the child picks, not the parent.
Widget childModeStart(ChildModeKid kid) {
  unawaited(kid.save());
  return kid.character != null
      ? ChildReadyScreen.childMode(kid)
      : HeroPickScreen(
          childName: kid.name,
          save: (c) => Api.updateChild(kid.childId, {'character': c}),
          next: (c) {
            final k = kid.withCharacter(c);
            unawaited(k.save());
            return ChildReadyScreen.childMode(k);
          },
        );
}

/// The yellow "Start Child Mode 🚀" button (P-12) and "Let's go!" style.
class YellowButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const YellowButton(this.label, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 58,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFFFB627),
        foregroundColor: navy,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: onTap,
      child: Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
    ),
  );
}

/// P-12 body: "Use your phone as Ali's" — the character and three short rules.
class ThisPhoneView extends StatelessWidget {
  final ChildModeKid kid;
  const ThisPhoneView(this.kid, {super.key});

  Widget _row(String emoji, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
          child: Text(emoji, style: const TextStyle(fontSize: 17)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              text,
              style: const TextStyle(fontSize: 15, color: navy, fontWeight: FontWeight.w600, height: 1.35),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 6),
      heroPicture(kid.character, 150),
      const SizedBox(height: 14),
      Text(
        tr("Use your phone as ${kid.name}'s", 'خلّي تليفونك بتاع ${kid.name}'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF3FC),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFD5E6F8)),
        ),
        child: Column(
          children: [
            _row(
              '🎯',
              tr('${kid.name} does missions and sees the points here.', '${kid.name} بيعمل المهمات ويشوف النقط هنا.'),
            ),
            _row(
              '🔒',
              tr(
                'Only you can leave Child Mode — with your PIN.',
                'إنت بس اللي تقدر تخرج من وضع الطفل، بالـ PIN بتاعك.',
              ),
            ),
            _row(
              '📱',
              tr(
                "Phone locking works only on ${kid.name}'s own Android phone.",
                'قفل التليفون بيشتغل بس على تليفون ${kid.name} الأندرويد.',
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

// ============================================================================
// C-04c Child Hub — Child Mode
// ============================================================================

// ============================================================================
// C-20 Exit Child Mode — Parent PIN
// ============================================================================

class ExitChildModeScreen extends StatefulWidget {
  final ChildModeKid kid;
  const ExitChildModeScreen(this.kid, {super.key});

  @override
  State<ExitChildModeScreen> createState() => _ExitChildModeScreenState();
}

class _ExitChildModeScreenState extends State<ExitChildModeScreen> {
  String pin = '';
  bool wrong = false, busy = false;
  String? message;
  DateTime? lockedUntil;
  Timer? tick;

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  int get _wait => lockedUntil == null ? 0 : lockedUntil!.difference(DateTime.now()).inSeconds.clamp(0, 9999);

  void _digit(String d) {
    if (busy || _wait > 0 || pin.length == 4) return;
    setState(() {
      pin += d;
      wrong = false;
      message = null;
    });
    if (pin.length == 4) _check();
  }

  void _delete() {
    if (busy || pin.isEmpty) return;
    setState(() => pin = pin.substring(0, pin.length - 1));
  }

  Future<void> _check() async {
    setState(() => busy = true);
    try {
      await Api.verifyPin(pin);
      await ChildModeKid.clear();
      if (mounted) goTo(context, const HomeScreen()); // P-13 Parent Home
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        wrong = true;
        if (e.code == 'PIN_WRONG') {
          final left = (e.details['triesLeft'] as num?)?.toInt() ?? 0;
          message = tr(
            'Wrong PIN. $left ${left == 1 ? 'try' : 'tries'} left.',
            'الـ PIN غلط. فاضل ${switch (left) {
              1 => 'محاولة واحدة',
              2 => 'محاولتين',
              _ => '$left محاولات',
            }}.',
          );
        } else if (e.code == 'PIN_LOCKED') {
          _lock(e.retryAfterSec);
        } else {
          message = e.friendly;
        }
      });
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (mounted) setState(() => pin = '');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _lock(int sec) {
    lockedUntil = DateTime.now().add(Duration(seconds: sec));
    message = null;
    tick?.cancel();
    tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {});
      if (_wait == 0) {
        t.cancel();
        setState(() {
          lockedUntil = null;
          wrong = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final wait = _wait;
    final back = Align(
      alignment: AlignmentDirectional.centerStart,
      child: BackSquareButton(onTap: () => Navigator.of(context).pop()), // stay in Child Mode
    );
    final header = <Widget>[
      const Sticker('assets/icons/ic_lock.png', size: 92),
      const SizedBox(height: 14),
      Text(
        tr('Parent PIN', 'PIN الأهل'),
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 6),
      Text(
        tr('Only a parent can leave Child Mode.', 'الأب أو الأم بس يقدروا يخرجوا من وضع الطفل.'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 15, color: grey),
      ),
      const SizedBox(height: 22),
      PinDots(pin.length, wrong: wrong, busy: busy),
      SizedBox(
        height: 36,
        child: Center(
          child: busy
              ? null // the dots bounce while it checks
              : wait > 0
              ? Chip2(
                  tr(
                    'Too many tries. Wait 0:${wait.toString().padLeft(2, '0')}',
                    'محاولات كتير. استنى 0:${wait.toString().padLeft(2, '0')}',
                  ),
                  color: amberText,
                  background: amberBg,
                  icon: Icons.hourglass_bottom_rounded,
                )
              : message == null
              ? null
              : Text(
                  message!,
                  style: const TextStyle(fontSize: 14, color: red, fontWeight: FontWeight.w700),
                ),
        ),
      ),
    ];
    final pad = Opacity(
      opacity: wait > 0 ? 0.4 : 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PinPad(onDigit: _digit, onDelete: _delete),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () async {
              // the account password (or Google) proves it's the parent: a new PIN, then out of Child Mode
              final ok = await Navigator.of(context).push<bool>(fadeRoute(const ForgotPinScreen()));
              if (ok != true || !context.mounted) return;
              await ChildModeKid.clear();
              if (!context.mounted) return;
              toast(context, tr('New PIN saved ✓', 'الـ PIN الجديد اتحفظ ✓'));
              goTo(context, const HomeScreen());
            },
            child: Text(
              tr('Forgot PIN?', 'نسيت الـ PIN؟'),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: blue),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          maxWidth: wide ? 1000 : 560,
          child: FillScroll(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: wide
                ? Column(
                    children: [
                      back,
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: header),
                            ),
                            Expanded(child: Center(child: pad)),
                          ],
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [back, const Spacer(), ...header, const SizedBox(height: 18), pad, const Spacer(flex: 2)],
                  ),
          ),
        ),
      ),
    );
  }
}
