// The child's own phone after setup:
// C-02s "You're all set, Lina!" (confetti, her hero, her real limits) → Let's go →
// C-04 Hub, one page: her hero and what it says, the time card (a ring with the time left, used of allowed,
// "earn more time" soon), today's quiet times (now / next / over), the Reward Shop (the parent's rewards,
// to look at only until missions bring stars), and one "coming soon" row (missions, messages, photos: Part 2).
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
import '../lang.dart';

const _amber = Color(0xFFFFC83D);
const _mint = Color(0xFFE6F8EF);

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
        ? tr('You get ${hoursWords(school)} a day', 'ليك ${hoursWords(school)} في اليوم')
        : tr(
            'You get ${hoursWords(school)} on school days and ${hoursWords(weekend)} on weekends',
            'ليك ${hoursWords(school)} في أيام المدرسة و${hoursWords(weekend)} في الإجازة',
          );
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
                          tr("You're all set, ${l.childName}!", 'كله جاهز يا ${l.childName}!'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: navy),
                        ),
                      ),
                      const SizedBox(height: 6),
                      PopIn(
                        delay: 250,
                        child: Text(
                          tr('Your phone is protected now. 🛡️', 'تليفونك محمي دلوقتي. 🛡️'),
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
                            check(tr('Missions give you extra time ⭐', 'المهمات بتديك وقت زيادة ⭐'), 520),
                            check(
                              tr(
                                'Calls always work, even when locked 📞',
                                'المكالمات شغالة على طول، حتى والتليفون مقفول 📞',
                              ),
                              640,
                            ),
                          ],
                        ),
                      ),
                      const Spacer(flex: 2),
                      PopIn(
                        delay: 800,
                        child: KidButton(
                          tr("Let's go! 🚀", 'يلا بينا! 🚀'),
                          onTap: () => goTo(context, ChildReadyScreen(l)),
                        ),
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

  List<(String, String, int)>? rewards; // the Reward Shop (title, emoji, points)

  /// The parent's rewards: Child Mode uses the parent's account, the child's phone its device token.
  Future<void> _loadRewards() async {
    try {
      final all = childMode ? await Api.rewards() : await Api.childRewards(l!.deviceToken);
      final list = [for (final r in all) (r.$2, r.$3, r.$4)]..sort((a, b) => a.$3.compareTo(b.$3));
      if (mounted) setState(() => rewards = list);
    } catch (_) {
      if (mounted && rewards == null) setState(() => rewards = const []);
    }
  }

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
    _loadRewards();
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
    if (guardKeys.every((k) => p[k] == true)) return false;
    leaving = true;
    unawaited(Guard.report(l!.deviceToken, p));
    if (mounted) goTo(context, ProtectScreen(l!));
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _read(); // back from Settings or another app
      _loadRewards();
    }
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
    if (childMode) {
      return tr(
        "Hi $first! You're playing on $who's phone. Have fun! 🎉",
        'أهلًا يا $first! إنت بتلعب على تليفون $who. استمتع! 🎉',
      );
    }
    switch (state) {
      case 'MANUAL':
        return tr(
          '$who paused your phone for a bit. Time for something fun offline! 🎨',
          '$who وقّف تليفونك شوية. وقت حاجة حلوة من غير موبايل! 🎨',
        );
      case 'TIME_UP':
        return tr(
          "That's all your screen time for today. Great job! 🌟",
          'ده كل وقت الشاشة بتاعك النهارده. برافو عليك! 🌟',
        );
      case 'SCHEDULE':
        return tr(
          "It's ${s['name'] ?? 'quiet'} time 🌙 Your phone is resting.",
          'دلوقتي وقت ${s['name'] ?? 'الراحة'} 🌙 تليفونك بيرتاح.',
        );
    }
    if (minutesLeft == null && s.isNotEmpty) {
      return tr('Hi $first! Have an awesome day 🎉', 'أهلًا يا $first! يومك جميل 🎉');
    }
    if (left <= 10) {
      return tr('Only ${hm(left)} left, $first. Finish up soon! ⏰', 'فاضل ${hm(left)} بس يا $first. خلّص قريب! ⏰');
    }
    return tr(
      'Hi $first! You have ${hm(left)} to play today 🎮',
      'أهلًا يا $first! قدامك ${hm(left)} تلعب النهارده 🎮',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Locked (by the parent, time's up, bedtime): GoPlay shows the lock screen too, nothing else to open.
    if (!childMode && s.isNotEmpty && state != 'OPEN') return const LockScreen(inApp: true);
    return PopScope(
      canPop: false,
      // Back: in Child Mode → Parent PIN; on the child's phone → leave the app
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (childMode) return _parent();
        SystemNavigator.pop();
      },
      child: Scaffold(
        body: SafeArea(child: PhoneWidth(child: _hub())),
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

  // ---- C-04 Hub: one page, top to bottom: hero · time · today's quiet times · coming soon ----
  Widget _hub() {
    final schedules = [for (final x in (s['schedules'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    return LayoutBuilder(
      builder: (context, box) {
        final hero = (box.maxWidth * 0.32).clamp(96.0, 150.0);
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
          children: [
            Row(
              children: [
                childMode
                    ? Chip2(
                        tr("🏠 On $who's phone", '🏠 على تليفون $who'),
                        color: const Color(0xFF8A5A00),
                        background: const Color(0xFFFFF1CC),
                        small: true,
                      )
                    : Chip2(tr('✓ Protected', '✓ محمي'), color: green, background: greenBg, small: true),
                const Spacer(),
                _roundButton(Icons.face_retouching_natural_rounded, tr('My hero', 'بطلي'), _myHero),
                if (childMode) ...[
                  const SizedBox(width: 8),
                  _roundButton(
                    Icons.lock_rounded,
                    tr('Back to the parent (PIN)', 'رجوع للأب أو الأم (PIN)'),
                    _parent,
                    label: tr('Parent', 'الأهل'),
                  ),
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
            PopIn(delay: 90, child: childMode ? _freePlay() : _timeCard()),
            if (!childMode) ...[
              const SizedBox(height: 22),
              _title('📅', tr('Today', 'النهارده')),
              const SizedBox(height: 10),
              PopIn(delay: 180, child: Column(children: _todayTimes(schedules))),
            ],
            const SizedBox(height: 22),
            PopIn(delay: 220, child: _shop()),
            const SizedBox(height: 22),
            _title('✨', tr('Coming soon', 'قريبًا')),
            const SizedBox(height: 10),
            PopIn(delay: 270, child: _soonStrip()),
            if (!childMode) ...[const SizedBox(height: 22), Center(child: ResetButton(link: l!))],
          ],
        );
      },
    );
  }

  Widget _title(String emoji, String text) => Row(
    children: [
      Text(emoji, style: const TextStyle(fontSize: 18)),
      const SizedBox(width: 8),
      Text(
        text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: navy),
      ),
    ],
  );

  /// The ring with the time left, the numbers next to it, and "Earn more time" (missions, Part 2).
  Widget _timeCard() {
    final share = allowed == 0 ? 0.0 : (left / allowed).clamp(0.0, 1.0);
    final low = left <= 10;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [BoxShadow(color: Color(0x120B1B3F), blurRadius: 16, offset: Offset(0, 5))],
      ),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 128,
                height: 128,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: share),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, child) => CustomPaint(
                    painter: _Ring(v, width: 14, low: low),
                    child: child,
                  ),
                  child: Center(
                    child: Text(
                      '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: navy,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      low ? tr('Almost done!', 'قرّب يخلص!') : tr('Time left today', 'الوقت الفاضل النهارده'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: low ? const Color(0xFFD9480F) : navy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr('Used ${hm(used)} of ${hm(allowed)}', 'استخدمت ${hm(used)} من ${hm(allowed)}'),
                      style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w700),
                    ),
                    if (allowed > limit) ...[
                      const SizedBox(height: 4),
                      Text(
                        tr('+${hm(allowed - limit)} extra today 🎉', '+${hm(allowed - limit)} زيادة النهارده 🎉'),
                        style: const TextStyle(fontSize: 13.5, color: green, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Pressable(
            onTap: () =>
                toast(context, tr('Missions are coming soon! 🎯', 'المهمات جاية قريب! 🎯'), info: true, above: 12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
              decoration: BoxDecoration(color: const Color(0xFFFFF6DB), borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  const Text('⭐', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      tr('Earn more time with missions', 'اكسب وقت زيادة بالمهمات'),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: navy),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                    child: Text(
                      tr('Soon', 'قريبًا'),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF8A6A00)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Child Mode: playing on the parent's phone, no timer.
  Widget _freePlay() => Container(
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
            tr('Free play time with $who. No timer on this phone!', 'وقت لعب مع $who. مفيش عدّاد على التليفون ده!'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
          ),
        ),
      ],
    ),
  );

  /// C-05 Reward Shop: the parent's rewards, cheapest first. To look at only for now: stars come
  /// with missions (Part 2), so every reward shows how many stars it needs.
  Widget _shop() {
    final list = rewards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _title('🎁', tr('Reward Shop', 'متجر الجوايز')),
            const Spacer(),
            Chip2(tr('⭐ 0 stars', '⭐ 0 نجمة'), color: Color(0xFF8A5A00), background: Color(0xFFFFF1CC), small: true),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          tr('Things you can get from $who with your stars', 'حاجات تاخدها من $who بنجومك'),
          style: const TextStyle(fontSize: 13.5, color: grey, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        if (list == null)
          const SizedBox(height: 150)
        else if (list.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                const Text('🎁', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('No rewards yet. Ask $who to add some!', 'مفيش جوايز لسه. اطلب من $who يضيف شوية!'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _RewardCard(
                list[i].$2,
                list[i].$1,
                list[i].$3,
                onTap: () => toast(
                  context,
                  tr(
                    'You need ${list[i].$3} ⭐ for this. Missions are coming soon to earn stars!',
                    'محتاج ${list[i].$3} ⭐ عشان دي. المهمات جاية قريب عشان تكسب نجوم!',
                  ),
                  info: true,
                  above: 12,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Missions, messages and photos come in Part 2: one small row instead of empty tabs.
  Widget _soonStrip() {
    Widget item(String emoji, String label, String note) => Expanded(
      child: Pressable(
        onTap: () => toast(context, note, info: true, above: 12),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Text(emoji, style: const TextStyle(fontSize: 28)),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: navy),
            ),
          ],
        ),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        item(
          '🎯',
          tr('Missions', 'المهمات'),
          tr('Fun real-life missions from $who are coming soon!', 'مهمات حلوة في الحقيقة من $who جاية قريب!'),
        ),
        item('💬', tr('Messages', 'الرسايل'), tr('Messages from $who are coming soon!', 'رسايل $who جاية قريب!')),
        item(
          '📸',
          tr('Photos', 'الصور'),
          tr('Your mission photos will live here. Coming soon!', 'صور مهماتك هتبقى هنا. قريبًا!'),
        ),
      ],
    );
  }

  /// Today's quiet times (bedtime, school …), earliest first: the one on now, the next one with
  /// how long until it starts, and the ones already over in grey.
  List<Widget> _todayTimes(List<Map<String, dynamic>> all) {
    const keys = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final today = keys[DateTime.now().weekday - 1];
    final list = [
      for (final x in all)
        if ((x['days'] as List?)?.contains(today) ?? true) x,
    ]..sort((a, b) => '${a['start']}'.compareTo('${b['start']}'));
    if (list.isEmpty) {
      return [
        _Row(
          '🌈',
          tr('No quiet times today', 'مفيش أوقات راحة النهارده'),
          tr('Only your daily limit counts today.', 'النهارده الحد اليومي بس هو اللي بيتحسب.'),
        ),
      ];
    }
    int mins(Object? t) {
      final p = '$t'.split(':');
      return p.length < 2 ? 0 : (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p[1]) ?? 0);
    }

    final n = DateTime.now(), now = n.hour * 60 + n.minute;
    var nextMarked = false;
    return [
      for (final x in list)
        () {
          final a = mins(x['start']), b = mins(x['end']);
          final on = a <= b ? now >= a && now < b : now >= a || now < b; // overnight: 21:00–07:00
          final over = !on && a <= b && now >= b;
          final next = !on && !over && !nextMarked;
          if (next) nextMarked = true;
          return _Row(
            _scheduleEmoji(x['name'] as String? ?? ''),
            x['name'] as String? ?? tr('Quiet time', 'وقت راحة'),
            '${clockTime(x['start'])} – ${clockTime(x['end'])}',
            tag: on ? tr('Now', 'دلوقتي') : (next ? tr('in ${hm(a - now)}', 'بعد ${hm(a - now)}') : null),
            dim: over,
          );
        }(),
    ];
  }

  static String _scheduleEmoji(String name) {
    final n = name.toLowerCase();
    if (n.contains('bed') || n.contains('sleep') || n.contains('نوم')) return '🌙';
    if (n.contains('school') || n.contains('مدرس')) return '🎒';
    if (n.contains('study') || n.contains('home')) return '📚';
    return '⏰';
  }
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

/// One reward in the child's shop: emoji, name, the stars it needs (🔒: no stars yet).
class _RewardCard extends StatelessWidget {
  final String emoji, title;
  final int points;
  final VoidCallback onTap;
  const _RewardCard(this.emoji, this.title, this.points, {required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      width: 136,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x120B1B3F), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFFFF6DB), shape: BoxShape.circle),
            child: Text(emoji.isEmpty ? '🎁' : emoji, style: const TextStyle(fontSize: 32)),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: navy, height: 1.2),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFFFFD43B), borderRadius: BorderRadius.circular(12)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_rounded, size: 13, color: Color(0xFF6B4E00)),
                const SizedBox(width: 4),
                Text(
                  tr('$points ⭐', '$points ⭐'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFF6B4E00)),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// One quiet time: emoji, name, hours, and a tag ("Now", "in 2h 10m"). [dim]: already over today.
class _Row extends StatelessWidget {
  final String emoji, title, sub;
  final String? tag;
  final bool dim;
  const _Row(this.emoji, this.title, this.sub, {this.tag, this.dim = false});

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dim ? 0.5 : 1,
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: tag == tr('Now', 'دلوقتي') ? Border.all(color: const Color(0xFF7C6CF2), width: 2) : null,
      ),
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
          if (tag != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: tag == tr('Now', 'دلوقتي') ? const Color(0xFF7C6CF2) : const Color(0xFFEFF4FB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                tag!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: tag == tr('Now', 'دلوقتي') ? Colors.white : navy,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The time-left ring: grey track, blue-to-green arc.
class _Ring extends CustomPainter {
  final double value, width;
  final bool low; // 10 minutes or less: orange
  _Ring(this.value, {this.width = 18, this.low = false});

  @override
  void paint(Canvas canvas, Size size) {
    final w = width;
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
        ..shader = SweepGradient(
          colors: low
              ? const [Color(0xFFF59E0B), Color(0xFFFF6B3D), Color(0xFFF59E0B)]
              : const [Color(0xFF1E88E5), Color(0xFF22C59A), Color(0xFF1E88E5)],
          transform: GradientRotation(-math.pi / 2),
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w,
    );
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.value != value || old.low != low;
}
