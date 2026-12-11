// The child's own phone after setup:
// C-02s "You're all set, Lina!" (confetti, her hero, her real limits) → Let's go →
// C-04 Hub (her hero tells her how much time is left, the time card, missions soon, Messages, Shop)
// and C-07 My time (a ring with the time left, the limit, quiet times). Tabs: Home · My time · Shop · My photos.
// The same home is Child Mode on the parent's phone (ChildReadyScreen.childMode), with a 🔒 Parent button.
// Live: the lock module sends every change (a minute less, Lock now, Unlock) and we read it again
// every 20 s, so the numbers are always the phone's own (they work offline too).
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:goplay_lock/goplay_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../guard.dart';
import '../store.dart';
import '../fun.dart';
import '../theme.dart';
import '../widgets.dart';
import 'child_mode_screens.dart';
import 'child_screens.dart';
import 'lock_screen.dart';
import 'my_hero_screen.dart';
import 'protect_screen.dart';

const _amber = Color(0xFFFFC83D);
const _mint = Color(0xFFE6F8EF);

/// "2h 40m" / "45m" / "3 hours"
String _hm(int min) {
  final h = min ~/ 60, m = min % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

String _hoursWords(int min) {
  final h = min ~/ 60, m = min % 60;
  if (m == 0) return '$h hour${h == 1 ? '' : 's'}';
  if (h == 0) return '$m minutes';
  return '${h}h ${m}m';
}

/// The big yellow kid button ("Let's go! 🚀").
class KidButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  const KidButton(this.label, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 60,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: _amber,
        foregroundColor: navy,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      onPressed: onTap == null
          ? null
          : () {
              HapticFeedback.lightImpact();
              onTap!();
            },
      child: Text(label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
    ),
  );
}

// ───────────────────────────── C-02s All set ─────────────────────────────

class AllSetScreen extends StatefulWidget {
  final ChildLink link;
  const AllSetScreen(this.link, {super.key});

  @override
  State<AllSetScreen> createState() => _AllSetScreenState();
}

class _AllSetScreenState extends State<AllSetScreen> {
  late int school = widget.link.todayLimitMin, weekend = widget.link.todayLimitMin;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _readLimits();
  }

  /// The limits the parent set (saved on the phone with the rules), not a fixed "3 hours".
  Future<void> _readLimits() async {
    try {
      final raw = (await GoplayLock.debugInfo())['policy'] as String?;
      final limits = raw == null ? null : (jsonDecode(raw) as Map<String, dynamic>)['limits'] as Map<String, dynamic>?;
      if (limits != null && mounted) {
        setState(() {
          school = limits['schoolDayMin'] as int? ?? school;
          weekend = limits['weekendMin'] as int? ?? weekend;
        });
      }
    } catch (_) {
      // keep today's limit
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.link;
    final time = weekend == school
        ? 'You get ${_hoursWords(school)} a day'
        : 'You get ${_hoursWords(school)} on school days and ${_hoursWords(weekend)} on weekends';
    Widget check(String text, int delay) => PopIn(
      delay: delay,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: const BoxDecoration(color: Color(0xFFCFF1E0), shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, color: green, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy, height: 1.3),
              ),
            ),
          ],
        ),
      ),
    );
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Stack(
          children: [
            SafeArea(
              child: PhoneWidth(
                child: FillScroll(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 18),
                  child: Column(
                    children: [
                      const Spacer(),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.4, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.elasticOut,
                        builder: (_, s, child) => Transform.scale(scale: s, child: child),
                        child: Bob(height: 10, child: heroPicture(l.character, 180)),
                      ),
                      const SizedBox(height: 18),
                      PopIn(
                        delay: 150,
                        child: Text(
                          "You're all set, ${l.childName}!",
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: navy),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const PopIn(
                        delay: 250,
                        child: Text(
                          'Your phone is protected now. 🛡️',
                          style: TextStyle(fontSize: 16.5, color: grey, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                        decoration: BoxDecoration(
                          color: _mint,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: const Color(0xFFBFEBD6), width: 1.5),
                        ),
                        child: Column(
                          children: [
                            check(time, 400),
                            check('Missions give you extra time ⭐', 520),
                            check('Calls always work, even when locked 📞', 640),
                          ],
                        ),
                      ),
                      const Spacer(flex: 2),
                      PopIn(
                        delay: 800,
                        child: KidButton("Let's go! 🚀", onTap: () => goTo(context, ChildReadyScreen(l))),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: Confetti()),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── C-04 Hub · C-07 My time ─────────────────────────────

/// The child's home: on the child's own phone ([link]) or in Child Mode on the parent's phone ([kid]).
/// Four tabs: Home · My time · Shop (soon) · My photos (soon).
/// In Child Mode there is no lock and no timer (BR-22), and the 🔒 Parent button (and Back) always
/// asks for the Parent PIN before the parent's own screens come back.
class ChildReadyScreen extends StatefulWidget {
  final ChildLink? link;
  final ChildModeKid? kid;
  const ChildReadyScreen(ChildLink this.link, {super.key}) : kid = null;
  const ChildReadyScreen.childMode(ChildModeKid this.kid, {super.key}) : link = null;

  @override
  State<ChildReadyScreen> createState() => _ChildReadyScreenState();
}

class _ChildReadyScreenState extends State<ChildReadyScreen> with WidgetsBindingObserver {
  Map<String, dynamic> s = {};
  int tab = 0;
  StreamSubscription<Map<dynamic, dynamic>>? sub;
  Timer? again;

  bool get childMode => widget.kid != null;
  ChildLink? get l => widget.link;
  String get state => childMode ? 'OPEN' : s['state'] as String? ?? 'OPEN';
  int get used => s['usedMin'] as int? ?? 0;
  int get allowed => s['allowedMin'] as int? ?? l?.todayLimitMin ?? 0;
  int get limit => s['limitMin'] as int? ?? l?.todayLimitMin ?? 0;
  int? get minutesLeft => s['minutesLeft'] as int?;
  int get left => state == 'OPEN' ? (minutesLeft ?? math.max(0, allowed - used)) : 0;
  String get who => widget.kid?.callMe ?? s['kidsCallMe'] as String? ?? l!.kidsCallMe;
  String? myHero; // just changed on C-08 (before the next policy sync)
  String? get character =>
      myHero ?? widget.kid?.character ?? s['character'] as String? ?? l?.character; // live policy first
  String get first => (widget.kid?.name ?? s['childName'] as String? ?? l!.childName).split(' ').first;

  @override
  void initState() {
    super.initState();
    if (childMode) return; // no lock module in Child Mode
    unawaited(Store.set('childPhone', '1')); // phones paired before this flag existed
    _read();
    sub = GoplayLock.events().listen((m) {
      if (m['type'] == 'state' && mounted) setState(() => s = {...s, ...Map<String, dynamic>.from(m)});
      if (m['type'] == 'changed' || m['type'] == 'unpaired') {
        myHero = null; // the parent may have changed the hero: show the server's one
        _read(); // live: the parent changed something / disconnected
      }
    });
    again = Timer.periodic(const Duration(seconds: 15), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) _read(); // not in the background
    });
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    sub?.cancel();
    again?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _read() async {
    if (await _unpaired() || await _protectionLost()) return;
    try {
      final v = Map<String, dynamic>.from(await GoplayLock.state());
      // The policy the phone saved last is always the newest (the guard's copy can be a tick behind):
      // the parent's schedules, the child's name and hero come from it.
      try {
        final raw = (await GoplayLock.debugInfo())['policy'] as String?;
        if (raw != null) {
          final p = jsonDecode(raw) as Map<String, dynamic>;
          if (p['schedules'] is List) v['schedules'] = p['schedules'];
          final child = p['child'] as Map<String, dynamic>?;
          if (child?['name'] != null) v['childName'] = child!['name'];
          if (child?['character'] != null) v['character'] = child!['character'];
        }
      } catch (_) {}
      if (mounted) setState(() => s = v);
    } catch (_) {
      // the lock module is not running yet: keep the link's numbers
    }
  }

  bool leaving = false;

  /// The parent disconnected this phone (or deleted the child): the lock module already stopped and
  /// forgot the link (PolicySync got 401), so this phone goes back to "Connect to your parent" (QR).
  Future<bool> _unpaired() async {
    if (leaving) return true;
    if (await ChildLink.load() != null) return false;
    leaving = true;
    if (mounted) goTo(context, const ChildConnectScreen());
    return true;
  }

  /// A required permission was turned off (MIUI does this to Accessibility after an update):
  /// tell the server (the parent gets "Protection is off") and go back to C-02 to turn it on again.
  Future<bool> _protectionLost() async {
    if (leaving) return true;
    final p = await Guard.permissions();
    if (requiredPerms.every((r) => p[r.key] == true)) return false;
    leaving = true;
    unawaited(Guard.report(l!.deviceToken, p));
    if (mounted) goTo(context, ProtectScreen(l!));
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _read(); // back from Settings or another app
  }

  void _parent() {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(fadeRoute<void>(ExitChildModeScreen(widget.kid!)));
  }

  Future<void> _myHero() async {
    final k = await Navigator.of(context).push<String>(
      fadeRoute(
        MyHeroScreen(
          current: character,
          save: (k) async {
            if (childMode) {
              await Api.updateChild(widget.kid!.childId, {'character': k});
            } else {
              await Api.childPickHero(l!.deviceToken, k);
              await l!.withCharacter(k).save();
            }
          },
        ),
      ),
    );
    if (k != null && mounted) setState(() => myHero = k);
  }

  /// What the hero says, by state.
  String get _bubble {
    if (childMode) return "Hi $first! You're playing on $who's phone. Have fun! 🎉";
    switch (state) {
      case 'MANUAL':
        return '$who paused your phone for a bit. Time for something fun offline! 🎨';
      case 'TIME_UP':
        return "That's all your screen time for today. Great job! 🌟";
      case 'SCHEDULE':
        return "It's ${s['name'] ?? 'quiet'} time 🌙 Your phone is resting.";
    }
    if (minutesLeft == null && s.isNotEmpty) return 'Hi $first! Have an awesome day 🎉';
    if (left <= 10) return 'Only ${_hm(left)} left, $first. Finish up soon! ⏰';
    return 'Hi $first! You have ${_hm(left)} to play today 🎮';
  }

  @override
  Widget build(BuildContext context) {
    // Locked (by the parent, time's up, bedtime): GoPlay shows the lock screen too, nothing else to open.
    if (!childMode && s.isNotEmpty && state != 'OPEN') return const LockScreen(inApp: true);
    return PopScope(
      canPop: false,
      // Back: another tab → Home; Home in Child Mode → Parent PIN; Home on the child's phone → leave the app
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (tab != 0) return setState(() => tab = 0);
        if (childMode) return _parent();
        SystemNavigator.pop();
      },
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey(tab),
                child: switch (tab) {
                  0 => _hub(),
                  1 => _myTime(),
                  2 => const _SoonTab(
                    '🎁',
                    'Reward Shop',
                    'Spend the stars you earn from missions on real rewards from your family.',
                  ),
                  _ => const _SoonTab(
                    '📸',
                    'My photos',
                    'Your mission photos will live here: drawings, Lego, cakes and more!',
                  ),
                },
              ),
            ),
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFFFF1CC),
          height: 70,
          onDestinationSelected: (i) {
            HapticFeedback.selectionClick();
            setState(() => tab = i);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded, color: Color(0xFFB7791F)),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.timer_outlined),
              selectedIcon: Icon(Icons.timer_rounded, color: Color(0xFFB7791F)),
              label: 'My time',
            ),
            NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront_rounded, color: Color(0xFFB7791F)),
              label: 'Shop',
            ),
            NavigationDestination(
              icon: Icon(Icons.photo_library_outlined),
              selectedIcon: Icon(Icons.photo_library_rounded, color: Color(0xFFB7791F)),
              label: 'My photos',
            ),
          ],
        ),
      ),
    );
  }

  Widget _roundButton(IconData icon, String tip, VoidCallback onTap, {String? label}) => Material(
    color: Colors.white,
    shape: const StadiumBorder(),
    elevation: 0,
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Tooltip(
        message: tip,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: label == null ? 10 : 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: navy, size: 22),
              if (label != null) ...[
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w900, color: navy),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  // ---- C-04 Hub ----
  Widget _hub() {
    final locked = state != 'OPEN';
    final share = allowed == 0 ? 0.0 : (used / allowed).clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, box) {
        final hero = (box.maxWidth * 0.32).clamp(96.0, 150.0);
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          children: [
            Row(
              children: [
                childMode
                    ? Chip2(
                        "🏠 On $who's phone",
                        color: const Color(0xFF8A5A00),
                        background: const Color(0xFFFFF1CC),
                        small: true,
                      )
                    : const Chip2('✓ Protected', color: green, background: greenBg, small: true),
                const Spacer(),
                _roundButton(Icons.face_retouching_natural_rounded, 'My hero', _myHero),
                if (childMode) ...[
                  const SizedBox(width: 8),
                  _roundButton(Icons.lock_rounded, 'Back to the parent (PIN)', _parent, label: 'Parent'),
                ],
              ],
            ),
            const SizedBox(height: 14),
            PopIn(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: _myHero,
                    child: Bob(
                      height: 6,
                      stopAfter: const Duration(seconds: 10),
                      child: HeroFace(character, size: hero, mood: 'hi'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _SpeechBubble(_bubble)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            PopIn(
              delay: 90,
              child: childMode
                  ? Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFE3F0FD), Color(0xFFF1F8FF)]),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        children: [
                          const Text('🎈', style: TextStyle(fontSize: 30)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Free play time with $who. No timer on this phone!',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Pressable(
                      onTap: () => setState(() => tab = 1),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: locked
                                ? const [Color(0xFFFFE9E6), Color(0xFFFFF4F2)]
                                : const [Color(0xFFE3F0FD), Color(0xFFF1F8FF)],
                          ),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(locked ? '🔒' : '⏳', style: const TextStyle(fontSize: 22)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(switch (state) {
                                    'MANUAL' => '$who paused your phone',
                                    'TIME_UP' => "Time's up for today",
                                    'SCHEDULE' => '${s['name'] ?? 'Quiet time'} 🌙',
                                    _ => 'Time left today',
                                  }, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
                                ),
                                if (!locked && minutesLeft != null || !locked && s.isEmpty)
                                  Text(
                                    _hm(left),
                                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: navy),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: share),
                              duration: const Duration(milliseconds: 900),
                              curve: Curves.easeOutCubic,
                              builder: (_, v, _) => ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: v,
                                  minHeight: 12,
                                  backgroundColor: Colors.white,
                                  color: locked ? red : blue,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Used ${_hm(used)} of ${_hm(allowed)} today',
                              style: const TextStyle(fontSize: 13.5, color: grey, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            PopIn(
              delay: 180,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6DB),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFFFE29A), width: 1.5),
                ),
                child: Row(
                  children: [
                    const Text('🎯', style: TextStyle(fontSize: 34)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Missions are coming soon!',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: navy),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Fun real-life missions from $who. Each one gives you extra time ⭐',
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: Color(0xFF8A5A00),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            PopIn(
              delay: 270,
              child: Row(
                children: [
                  Expanded(
                    child: _Tile(
                      'assets/icons/ic_message.png',
                      'Messages',
                      'From $who · Soon',
                      onTap: () => toast(context, 'Messages from $who are coming soon!', info: true, above: 12),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _Tile('🎁', 'Reward Shop', 'Soon', onTap: () => setState(() => tab = 2))),
                ],
              ),
            ),
            if (!childMode) ...[const SizedBox(height: 26), Center(child: ResetButton(link: l!))],
          ],
        );
      },
    );
  }

  // ---- C-07 My time ----
  Widget _myTime() {
    if (childMode) {
      return _SoonTab(
        '🎈',
        'No timer here',
        "On $who's phone you play together, so there is no time limit. Your own phone counts your time.",
        soon: false,
      );
    }
    final schedules = [for (final x in (s['schedules'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final share = allowed == 0 ? 0.0 : (left / allowed).clamp(0.0, 1.0);
    final h = left ~/ 60, m = left % 60;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      children: [
        const Center(
          child: Text(
            'My screen time',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy),
          ),
        ),
        const SizedBox(height: 18),
        Center(
          child: SizedBox(
            width: 230,
            height: 230,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: state == 'OPEN' ? share : 0),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeOutCubic,
              builder: (_, v, child) => CustomPaint(painter: _Ring(v), child: child),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state == 'OPEN' ? '$h:${m.toString().padLeft(2, '0')}' : '🔒',
                      style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: navy, height: 1.1),
                    ),
                    Text(
                      state == 'OPEN' ? 'left today' : 'locked now',
                      style: const TextStyle(fontSize: 15, color: grey, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: _Stat(_hm(limit), 'daily limit')),
            const SizedBox(width: 12),
            Expanded(child: _Stat(_hm(used), 'used today')),
          ],
        ),
        const SizedBox(height: 14),
        // Earn more time (missions): Part 2
        Pressable(
          onTap: () => toast(context, 'Missions are coming soon! 🎯', info: true, above: 12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFD43B),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [BoxShadow(color: Color(0xFFE0B100), offset: Offset(0, 5))],
            ),
            child: Row(
              children: [
                const Text('⭐', style: TextStyle(fontSize: 26)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Earn more time',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: navy),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Coming soon',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF8A6A00)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          "Today's times",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 10),
        ..._todayTimes(schedules),
      ],
    );
  }

  /// Today's quiet times (bedtime, school …), earliest first; the one running now is marked.
  List<Widget> _todayTimes(List<Map<String, dynamic>> all) {
    const keys = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final today = keys[DateTime.now().weekday - 1];
    final list = [
      for (final x in all)
        if ((x['days'] as List?)?.contains(today) ?? true) x,
    ]..sort((a, b) => '${a['start']}'.compareTo('${b['start']}'));
    if (list.isEmpty) {
      return [_Row('🌈', 'No quiet times today', 'Only your daily limit counts today.')];
    }
    int mins(Object? t) {
      final p = '$t'.split(':');
      return p.length < 2 ? 0 : (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
    }

    final n = DateTime.now(), now = n.hour * 60 + n.minute;
    return [
      for (final x in list)
        () {
          final a = mins(x['start']), b = mins(x['end']);
          final on = a <= b ? now >= a && now < b : now >= a || now < b; // overnight: 21:00–07:00
          return _Row(
            _scheduleEmoji(x['name'] as String? ?? ''),
            on ? '${x['name'] ?? 'Quiet time'} · now' : x['name'] as String? ?? 'Quiet time',
            'Phone rests ${_time(x['start'])} – ${_time(x['end'])}',
          );
        }(),
    ];
  }

  /// "21:00" → "9:00 PM"
  static String _time(Object? t) {
    final p = '$t'.split(':');
    if (p.length < 2) return '$t';
    final h = int.tryParse(p[0]) ?? 0;
    return '${h % 12 == 0 ? 12 : h % 12}:${p[1]} ${h < 12 ? 'AM' : 'PM'}';
  }

  static String _scheduleEmoji(String name) {
    final n = name.toLowerCase();
    if (n.contains('bed') || n.contains('sleep') || n.contains('نوم')) return '🌙';
    if (n.contains('school') || n.contains('مدرس')) return '🎒';
    if (n.contains('study') || n.contains('home')) return '📚';
    return '⏰';
  }
}

/// A tab that is coming soon (Shop, My photos), or a friendly note.
class _SoonTab extends StatelessWidget {
  final String emoji, title, text;
  final bool soon;
  const _SoonTab(this.emoji, this.title, this.text, {this.soon = true});

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 140,
            height: 140,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFFFF1CC), shape: BoxShape.circle),
            child: Bob(
              stopAfter: const Duration(seconds: 6),
              child: Text(emoji, style: const TextStyle(fontSize: 64)),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
          ),
          if (soon) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xFFF1ECFF), borderRadius: BorderRadius.circular(12)),
              child: const Text(
                'Coming soon',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF5B45D9)),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15.5, color: grey, fontWeight: FontWeight.w600, height: 1.4),
          ),
        ],
      ),
    ),
  );
}

/// The white bubble next to the hero.
class _SpeechBubble extends StatelessWidget {
  final String text;
  const _SpeechBubble(this.text);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 300),
    child: Container(
      key: ValueKey(text),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFCFE3F7), width: 2),
        boxShadow: const [BoxShadow(color: Color(0x0F0B1B3F), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: navy, height: 1.3),
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  final String emoji, title, sub;
  final VoidCallback onTap;
  const _Tile(this.emoji, this.title, this.sub, {required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x0F0B1B3F), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // an emoji, or one of our pictures (assets/icons/…)
          emoji.startsWith('assets/')
              ? Image.asset(emoji, width: 40, height: 40, cacheWidth: 120)
              : Text(emoji, style: const TextStyle(fontSize: 32)),
          const SizedBox(height: 10),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: const TextStyle(fontSize: 13, color: grey, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    ),
  );
}

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat(this.value, this.label);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: grey, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  final String emoji, title, sub;
  const _Row(this.emoji, this.title, this.sub);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFFF4F7FB), borderRadius: BorderRadius.circular(14)),
          child: Text(emoji, style: const TextStyle(fontSize: 22)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
              ),
              Text(sub, style: const TextStyle(fontSize: 13.5, color: grey)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// The time-left ring: grey track, blue-to-green arc.
class _Ring extends CustomPainter {
  final double value;
  _Ring(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    const w = 18.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(w / 2);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = const Color(0xFFE6ECF3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w,
    );
    if (value <= 0) return;
    canvas.drawArc(
      r,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..shader = const SweepGradient(
          colors: [Color(0xFF1E88E5), Color(0xFF22C59A), Color(0xFF1E88E5)],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w,
    );
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.value != value;
}
