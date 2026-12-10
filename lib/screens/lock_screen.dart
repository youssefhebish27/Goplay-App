// The lock screen, drawn over every app on the child's phone (and inside GoPlay while locked):
// C-06b "Phone break" (the parent paused it) · C-05 "That's all for today" · C-06 Bedtime / a schedule.
//
// Design: calm, not scary. A soft background in the child's hero colour (a quiet night at bedtime),
// the hero talking kindly in a round frame, one short title, a white countdown card, a few ideas
// for something to do offline, and only two buttons: Call Mum/Dad and Emergency.
// Responsive: every size comes from the screen (phone, small phone, tablet, landscape),
// and the two buttons are always on screen.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:goplay_lock/goplay_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../setup.dart';
import '../theme.dart';

/// "assets/characters/k4_girl_pink_talk.webp"
String moodAsset(String? character, String mood) =>
    'assets/characters/${character ?? 'k1_boy_yellow'}${mood.isEmpty ? '.png' : '_$mood.webp'}';

class LockScreen extends StatefulWidget {
  /// Shown inside GoPlay (the child opened the app while locked). Same look.
  final bool inApp;
  const LockScreen({super.key, this.inApp = false});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

/// Everything that changes between the three kinds of lock.
class _Look {
  final bool night;
  final String chip, title, line, mood;
  final List<String> ideas;
  const _Look({
    required this.night,
    required this.chip,
    required this.title,
    required this.line,
    required this.mood,
    required this.ideas,
  });
}

class _LockScreenState extends State<LockScreen> {
  Map<String, dynamic> s = {};
  StreamSubscription<Map<dynamic, dynamic>>? sub;

  @override
  void initState() {
    super.initState();
    GoplayLock.state().then((v) => mounted ? setState(() => s = v) : null);
    sub = GoplayLock.events().listen((e) {
      if (e['type'] == 'state' && mounted) setState(() => s = Map<String, dynamic>.from(e));
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  String get who => (s['kidsCallMe'] as String?) ?? 'Mum';
  String get name => ((s['childName'] as String?) ?? '').split(' ').first;
  String? get character => s['character'] as String?;
  Color get heroColor => heroes[character]?.$3 ?? const Color(0xFF7B8CF6);

  _Look get look {
    final until = s['until'] is int ? s['until'] as int : null;
    return switch (s['state'] as String?) {
      'TIME_UP' => const _Look(
        night: false,
        chip: "⏳  Time's up",
        title: "That's all for today",
        line: 'Great job! Your phone rests until tomorrow.',
        mood: 'talk',
        ideas: _day,
      ),
      'SCHEDULE' => _Look(
        night: true,
        chip: '🌙  ${s['name'] ?? 'Quiet time'}',
        title: name.isEmpty ? 'Sleep well!' : 'Sleep well, $name!',
        line: 'Your phone is resting too.',
        mood: 'happy',
        ideas: const ['📖 A bedtime story', '🧸 Cuddle time', '🦷 Brush your teeth', '💭 Sweet dreams'],
      ),
      _ => _Look(
        night: false,
        chip: '⏸  Phone break',
        title: 'Time for a little break',
        line: until == null
            ? '$who paused your phone. It opens when $who says so.'
            : '$who paused your phone for a while.',
        mood: 'talk',
        ideas: _day,
      ),
    };
  }

  static const _day = [
    '🎨 Draw your hero',
    '📚 Read a story',
    '⚽ Play outside',
    '🧱 Build something',
    '🧩 Do a puzzle',
    '🌱 Water a plant',
  ];

  @override
  Widget build(BuildContext context) {
    final l = look;
    final until = s['until'] is int && s['state'] != 'TIME_UP' ? s['until'] as int : null;
    final ink = l.night ? Colors.white : navy;
    final soft = l.night ? const Color(0xB3FFFFFF) : grey;
    return PopScope(
      canPop: false, // Back does nothing
      child: Scaffold(
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: l.night
                  ? const [Color(0xFF151C45), Color(0xFF26306E)]
                  : [Color.lerp(heroColor, Colors.white, 0.80)!, const Color(0xFFF7F9FC)],
            ),
          ),
          child: CustomPaint(
            painter: _Sky(night: l.night, tint: heroColor),
            child: SafeArea(
              child: s.isEmpty
                  ? const SizedBox.expand() // the state arrives in a moment: no flash of the wrong lock
                  : LayoutBuilder(
                      builder: (context, box) {
                        final w = box.maxWidth, h = box.maxHeight;
                        final wide = w > h && w >= 560; // landscape phone or tablet
                        // one scale for text and spacing, from the shorter side (360 dp phone = 1.0)
                        final k = (math.min(w, h) / 360).clamp(0.85, 1.4);
                        final hero = wide
                            ? math.min(h * 0.42, w * 0.26)
                            : (math.min(w * 0.46, h * 0.25)).clamp(96.0, 300.0);

                        final top = _Top(
                          look: l,
                          character: character,
                          heroColor: heroColor,
                          heroSize: hero,
                          k: k,
                          ink: ink,
                          soft: soft,
                        );
                        final middle = Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _TimeCard(until: until, night: l.night, k: k, who: who, timeUp: s['state'] == 'TIME_UP'),
                            SizedBox(height: 14 * k),
                            _Ideas(l.ideas, night: l.night, k: k),
                          ],
                        );
                        final buttons = _Buttons(who: who, phone: s['parentPhone'] as String?, night: l.night, k: k);

                        final pad = EdgeInsets.symmetric(horizontal: (w * 0.06).clamp(16.0, 40.0), vertical: 12 * k);
                        if (wide) {
                          return Padding(
                            padding: pad,
                            child: Row(
                              children: [
                                Expanded(child: _fit(top)),
                                SizedBox(width: 24 * k),
                                Expanded(
                                  child: Column(
                                    children: [
                                      Expanded(child: _fit(middle)),
                                      buttons,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Padding(
                              padding: pad,
                              child: Column(
                                children: [
                                  // everything above the buttons: centred, and it scrolls only if the screen is very short
                                  Expanded(
                                    child: _fit(
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          top,
                                          SizedBox(height: 18 * k),
                                          middle,
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 12 * k),
                                  buttons,
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// Centred in the space; scrolls (instead of overflowing) on a very short window.
  Widget _fit(Widget child) => LayoutBuilder(
    builder: (context, c) => SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: c.maxHeight),
        child: Center(child: child),
      ),
    ),
  );
}

/// The chip, the hero and the title.
class _Top extends StatelessWidget {
  final _Look look;
  final String? character;
  final Color heroColor, ink, soft;
  final double heroSize, k;
  const _Top({
    required this.look,
    required this.character,
    required this.heroColor,
    required this.heroSize,
    required this.k,
    required this.ink,
    required this.soft,
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: EdgeInsets.symmetric(horizontal: 14 * k, vertical: 6 * k),
        decoration: BoxDecoration(
          color: look.night ? const Color(0x1FFFFFFF) : Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: look.night
              ? null
              : const [BoxShadow(color: Color(0x120B1B3F), blurRadius: 10, offset: Offset(0, 3))],
        ),
        child: Text(
          look.chip,
          style: TextStyle(fontSize: 13.5 * k, fontWeight: FontWeight.w800, color: ink),
        ),
      ),
      SizedBox(height: 16 * k),
      _HeroFrame(character: character, mood: look.mood, color: heroColor, size: heroSize, night: look.night),
      SizedBox(height: 16 * k),
      Text(
        look.title,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 22 * k, fontWeight: FontWeight.w900, color: ink, height: 1.2),
      ),
      SizedBox(height: 6 * k),
      Text(
        look.line,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 14.5 * k, fontWeight: FontWeight.w600, color: soft, height: 1.35),
      ),
    ],
  );
}

/// The hero in a soft round frame: the picture's flat bottom edge disappears into the circle.
/// Breathes for a few seconds, then rests (the lock can stay up for hours); a tap wakes it up.
class _HeroFrame extends StatefulWidget {
  final String? character, mood;
  final Color color;
  final double size;
  final bool night;
  const _HeroFrame({
    required this.character,
    required this.mood,
    required this.color,
    required this.size,
    required this.night,
  });

  @override
  State<_HeroFrame> createState() => _HeroFrameState();
}

class _HeroFrameState extends State<_HeroFrame> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  Timer? rest;

  @override
  void initState() {
    super.initState();
    _wake();
  }

  void _wake() {
    c.repeat(reverse: true);
    rest?.cancel();
    rest = Timer(const Duration(seconds: 6), () {
      if (mounted) c.animateTo(0, duration: const Duration(milliseconds: 500), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    rest?.cancel();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.size;
    final picture = Image.asset(
      moodAsset(widget.character, widget.mood ?? 'talk'),
      width: d * 0.98,
      fit: BoxFit.fitWidth,
      alignment: Alignment.bottomCenter,
      cacheWidth: (d * 2.4).round(),
      errorBuilder: (_, _, _) => Image.asset(moodAsset(widget.character, ''), width: d, fit: BoxFit.cover),
    );
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _wake();
      },
      child: RepaintBoundary(
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.night ? const Color(0x1AFFFFFF) : Colors.white,
            border: Border.all(
              color: widget.night ? const Color(0x33FFFFFF) : widget.color.withValues(alpha: 0.55),
              width: math.max(3, d * 0.025),
            ),
            boxShadow: [
              BoxShadow(
                color: (widget.night ? Colors.black : widget.color).withValues(alpha: 0.18),
                blurRadius: d * 0.18,
                offset: Offset(0, d * 0.05),
              ),
            ],
          ),
          child: ClipOval(
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          widget.color.withValues(alpha: widget.night ? 0.25 : 0.30),
                          widget.color.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                // the picture sits on the bottom of the circle and gently rises and falls
                AnimatedBuilder(
                  animation: c,
                  builder: (_, child) => Positioned(
                    left: 0,
                    right: 0,
                    bottom: -d * 0.02 + d * 0.035 * Curves.easeInOut.transform(c.value),
                    child: child!,
                  ),
                  child: RepaintBoundary(child: picture),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Opens in 24:18" on a white card (or a short line when only the parent can open it).
class _TimeCard extends StatelessWidget {
  final int? until;
  final bool night, timeUp;
  final double k;
  final String who;
  const _TimeCard({required this.until, required this.night, required this.k, required this.who, required this.timeUp});

  @override
  Widget build(BuildContext context) {
    final ink = night ? Colors.white : navy;
    final label = until == null ? 'Opens' : 'Opens in';
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 18 * k, vertical: 12 * k),
      decoration: BoxDecoration(
        color: night ? const Color(0x14FFFFFF) : Colors.white,
        borderRadius: BorderRadius.circular(20 * k),
        border: night ? Border.all(color: const Color(0x26FFFFFF)) : null,
        boxShadow: night ? null : const [BoxShadow(color: Color(0x0F0B1B3F), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Row(
        children: [
          Text('🕒', style: TextStyle(fontSize: 22 * k)),
          SizedBox(width: 12 * k),
          Text(
            label,
            style: TextStyle(
              fontSize: 14.5 * k,
              fontWeight: FontWeight.w700,
              color: night ? const Color(0xB3FFFFFF) : grey,
            ),
          ),
          const Spacer(),
          if (until != null)
            _Countdown(until!, size: 28 * k, color: ink)
          else
            Text(
              timeUp ? 'Tomorrow' : 'When $who says',
              style: TextStyle(fontSize: 17 * k, fontWeight: FontWeight.w900, color: ink),
            ),
        ],
      ),
    );
  }
}

/// "Ideas for now": 3 small chips that change every few seconds.
class _Ideas extends StatefulWidget {
  final List<String> ideas;
  final bool night;
  final double k;
  const _Ideas(this.ideas, {required this.night, required this.k});

  @override
  State<_Ideas> createState() => _IdeasState();
}

class _IdeasState extends State<_Ideas> {
  int start = 0;
  Timer? t;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 7), (_) {
      // only while the lock screen is on screen
      if (mounted && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) setState(() => start += 3);
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = widget.k, night = widget.night;
    final n = widget.ideas.length;
    final shown = [for (var i = 0; i < math.min(3, n); i++) widget.ideas[(start + i) % n]];
    return Column(
      children: [
        Text(
          night ? 'Before you sleep' : 'Ideas for now',
          style: TextStyle(
            fontSize: 13.5 * k,
            fontWeight: FontWeight.w800,
            color: night ? const Color(0xB3FFFFFF) : grey,
          ),
        ),
        SizedBox(height: 8 * k),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: Wrap(
            key: ValueKey(start),
            alignment: WrapAlignment.center,
            spacing: 8 * k,
            runSpacing: 8 * k,
            children: [
              for (final x in shown)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12 * k, vertical: 8 * k),
                  decoration: BoxDecoration(
                    color: night ? const Color(0x14FFFFFF) : Colors.white,
                    borderRadius: BorderRadius.circular(16 * k),
                    border: Border.all(color: night ? const Color(0x26FFFFFF) : line),
                  ),
                  child: Text(
                    x,
                    style: TextStyle(
                      fontSize: 13.5 * k,
                      fontWeight: FontWeight.w800,
                      color: night ? Colors.white : navy,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Call Mum/Dad (main) and Emergency. Calls always work, even while locked.
class _Buttons extends StatelessWidget {
  final String who;
  final String? phone;
  final bool night;
  final double k;
  const _Buttons({required this.who, required this.phone, required this.night, required this.k});

  @override
  Widget build(BuildContext context) {
    final h = (52 * k).clamp(48.0, 64.0);
    Widget button(String text, IconData icon, Color bg, Color fg, Color? border, VoidCallback onTap) => Expanded(
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: border == null ? BorderSide.none : BorderSide(color: border, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: SizedBox(
            height: h,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 20 * k),
                SizedBox(width: 8 * k),
                Flexible(
                  child: Text(
                    text,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontSize: 15.5 * k, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        button('Call $who', Icons.call_rounded, blue, Colors.white, null, () => GoplayLock.dial(phone)),
        SizedBox(width: 12 * k),
        button(
          'Emergency',
          Icons.emergency_rounded,
          night ? const Color(0x14FFFFFF) : Colors.white,
          night ? const Color(0xFFFF8A80) : red,
          night ? const Color(0x40FF8A80) : const Color(0x40D64545),
          () => GoplayLock.dial('123'),
        ),
      ],
    );
  }
}

/// The "24:18". Only these digits redraw every second, and only while the screen is shown.
class _Countdown extends StatefulWidget {
  final int untilMs;
  final double size;
  final Color color;
  const _Countdown(this.untilMs, {required this.size, required this.color});
  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  late final Timer tick;

  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) setState(() {});
    });
  }

  @override
  void dispose() {
    tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = DateTime.fromMillisecondsSinceEpoch(widget.untilMs).difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    String two(int n) => n.toString().padLeft(2, '0');
    final h = left.inHours, m = left.inMinutes % 60, sec = left.inSeconds % 60;
    return RepaintBoundary(
      child: Text(
        h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}',
        style: TextStyle(
          color: widget.color,
          fontSize: widget.size,
          fontWeight: FontWeight.w900,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Day: a few big soft bubbles in the hero colour. Night: small stars. Always in the same places.
class _Sky extends CustomPainter {
  final bool night;
  final Color tint;
  _Sky({required this.night, required this.tint});

  static const _stars = [
    (0.08, 0.07, 2.4),
    (0.80, 0.05, 3.0),
    (0.55, 0.11, 1.8),
    (0.92, 0.20, 2.2),
    (0.20, 0.22, 1.6),
    (0.05, 0.40, 2.0),
    (0.94, 0.46, 1.6),
    (0.14, 0.68, 1.8),
    (0.88, 0.74, 1.6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (night) {
      final p = Paint()..color = const Color(0x99FFFFFF);
      for (final (x, y, r) in _stars) {
        canvas.drawCircle(Offset(x * size.width, y * size.height), r, p);
      }
      return;
    }
    final p = Paint()..color = tint.withValues(alpha: 0.10);
    final s = math.min(size.width, size.height);
    canvas.drawCircle(Offset(size.width * 0.95, size.height * 0.08), s * 0.28, p);
    canvas.drawCircle(Offset(size.width * 0.02, size.height * 0.48), s * 0.20, p);
    canvas.drawCircle(Offset(size.width * 0.90, size.height * 0.92), s * 0.24, p);
  }

  @override
  bool shouldRepaint(_Sky old) => old.night != night || old.tint != tint;
}
