// Chapter 9 — Child Mode on the parent's phone (the child has no phone of his own):
// P-12 (Connect → This phone) → C-04c Child Hub — Child Mode → lock / Android back → C-20 Parent PIN → P-13 Home.
// No locking and no time limit in Child Mode (BR-22). Part 1 build: the hub shows the character and
// "Missions come soon!"; no tabs.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'hero_screen.dart';
import '../api.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_screen.dart';

/// Who uses the phone in Child Mode.
class ChildModeKid {
  final String childId, name, callMe;
  final String? character; // null until the child picks his hero
  const ChildModeKid({required this.childId, required this.name, required this.character, required this.callMe});

  ChildModeKid withCharacter(String c) => ChildModeKid(childId: childId, name: name, character: c, callMe: callMe);
}

/// Child Mode starts with "Pick your hero" the first time: the child picks, not the parent.
Widget childModeStart(ChildModeKid kid) => kid.character != null
    ? ChildModeHubScreen(kid)
    : HeroPickScreen(
        childName: kid.name,
        save: (c) => Api.updateChild(kid.childId, {'character': c}),
        next: (c) => ChildModeHubScreen(kid.withCharacter(c)),
      );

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
        "Use your phone as ${kid.name}'s",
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
            _row('🎯', '${kid.name} does missions and sees the points here.'),
            _row('🔒', 'Only you can leave Child Mode — with your PIN.'),
            _row('📱', "Phone locking works only on ${kid.name}'s own Android phone."),
          ],
        ),
      ),
    ],
  );
}

// ============================================================================
// C-04c Child Hub — Child Mode
// ============================================================================

class ChildModeHubScreen extends StatelessWidget {
  final ChildModeKid kid;
  const ChildModeHubScreen(this.kid, {super.key});

  void _exit(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExitChildModeScreen(kid)));

  Widget _tile(BuildContext context, String emoji, String title) => Expanded(
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => toast(context, '$title comes soon!'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 30)),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
              ),
              const SizedBox(height: 4),
              const Chip2('Soon', color: amberText, background: amberBg, small: true),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final hello = Row(
      children: [
        heroPicture(kid.character, wide ? 150 : 120),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFBFDDF7), width: 2),
            ),
            child: Text(
              'Hi ${kid.name}! Ready for an adventure? 🚀',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy, height: 1.3),
            ),
          ),
        ),
      ],
    );
    final mode = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(color: const Color(0xFFE3F0FD), borderRadius: BorderRadius.circular(14)),
      child: Text(
        "📱  Child Mode · on ${kid.callMe}'s phone",
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF1B5FA8)),
      ),
    );
    final missions = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7E0),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFFE3A3), width: 1.5),
      ),
      child: Column(
        children: [
          const Text('🎯', style: TextStyle(fontSize: 42)),
          const SizedBox(height: 8),
          const Text(
            'Missions come soon!',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
          ),
          const SizedBox(height: 4),
          Text(
            '${kid.callMe} will add fun missions for you here. Finish them to earn points ⭐',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14.5, color: Color(0xFF7A5B12), height: 1.4),
          ),
        ],
      ),
    );
    final tiles = Row(
      children: [_tile(context, '🎁', 'Reward Shop'), const SizedBox(width: 12), _tile(context, '🏅', 'My rewards')],
    );
    return PopScope(
      canPop: false, // Android back → C-20 Parent PIN
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _exit(context);
      },
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            maxWidth: wide ? 1000 : 560,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFC83D),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          '⭐ 0',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
                        ),
                      ),
                      const Spacer(),
                      Material(
                        color: Colors.white,
                        elevation: 1,
                        shadowColor: const Color(0x22000000),
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _exit(context),
                          child: const SizedBox(
                            width: 48,
                            height: 48,
                            child: Icon(Icons.lock_outline_rounded, color: navy),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: FillScroll(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                    child: wide
                        // tablet sideways: hello on the left, missions and tiles on the right
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: Column(children: [hello, const SizedBox(height: 14), mode])),
                              const SizedBox(width: 20),
                              Expanded(child: Column(children: [missions, const SizedBox(height: 14), tiles])),
                            ],
                          )
                        : Column(
                            children: [
                              hello,
                              const SizedBox(height: 14),
                              mode,
                              const SizedBox(height: 16),
                              missions,
                              const SizedBox(height: 14),
                              tiles,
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
}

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
      if (mounted) goTo(context, const HomeScreen()); // P-13 Parent Home
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        wrong = true;
        if (e.code == 'PIN_WRONG') {
          final left = (e.details['triesLeft'] as num?)?.toInt() ?? 0;
          message = 'Wrong PIN. $left ${left == 1 ? 'try' : 'tries'} left.';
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
      const Text(
        'Parent PIN',
        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 6),
      const Text(
        'Only a parent can leave Child Mode.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 15, color: grey),
      ),
      const SizedBox(height: 22),
      PinDots(pin.length, wrong: wrong),
      SizedBox(
        height: 36,
        child: Center(
          child: busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              : wait > 0
              ? Chip2(
                  'Too many tries. Wait 0:${wait.toString().padLeft(2, '0')}',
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
            onPressed: () => toast(context, 'Forgot PIN comes in the next part. For now, use your PIN.'),
            child: const Text(
              'Forgot PIN?',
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
