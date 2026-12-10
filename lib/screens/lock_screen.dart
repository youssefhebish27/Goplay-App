// The lock screen, drawn over every app on the child's phone (and inside GoPlay while locked):
// C-06b "Dad locked your phone" · C-05 "Time's up for today" · C-06 Bedtime / a schedule.
// The child's own hero (sad when the phone is locked, sleepy-happy at bedtime), a countdown,
// ideas for something fun offline, and only two buttons: Call Mum/Dad and Emergency.
// There is no "Open GoPlay" here: while locked, GoPlay shows this same screen.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:goplay_lock/goplay_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../fun.dart';

/// "assets/characters/k4_girl_pink_sad.webp"; the plain picture if the mood is missing.
String moodAsset(String? character, String mood) =>
    'assets/characters/${character ?? 'k1_boy_yellow'}${mood.isEmpty ? '.png' : '_$mood.webp'}';

class LockScreen extends StatefulWidget {
  /// Shown inside GoPlay (the child opened the app while locked): no Back, same look.
  final bool inApp;
  const LockScreen({super.key, this.inApp = false});
  @override
  State<LockScreen> createState() => _LockScreenState();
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

  @override
  Widget build(BuildContext context) {
    final state = s['state'] as String?;
    final until = s['until'] is int ? s['until'] as int : null;
    final bedtime = state == 'SCHEDULE';
    final (List<Color> sky, String title, String line) = switch (state) {
      'TIME_UP' => (
        const [Color(0xFFFF8A65), Color(0xFFF06292), Color(0xFFBA68C8)],
        "Time's up for today",
        'Your phone rests until tomorrow',
      ),
      'SCHEDULE' => (
        const [Color(0xFF0F1C4D), Color(0xFF232C72), Color(0xFF3B3F99)],
        '${s['name'] ?? 'Quiet'} time',
        'Your phone is resting',
      ),
      _ => (
        const [Color(0xFF5C6CF0), Color(0xFF7B6CF6), Color(0xFF9B6CF6)],
        '$who paused your phone',
        until == null ? 'It opens when $who unlocks it' : 'It opens in',
      ),
    };
    return PopScope(
      canPop: false, // Back does nothing
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky),
          ),
          child: CustomPaint(
            painter: _Sky(night: bedtime),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    // Call and Emergency are always on screen at the bottom; everything above them
                    // shrinks to fit a short screen (over other apps the window is shorter).
                    child: Column(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SizedBox(
                              width: math.min(MediaQuery.sizeOf(context).width - 48, 432),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // the hero in a soft glow: sad when locked, smiling at bedtime
                                  PopIn(
                                    child: Bob(
                                      height: 8,
                                      stopAfter: const Duration(seconds: 8),
                                      child: Container(
                                        width: 210,
                                        height: 210,
                                        padding: const EdgeInsets.all(14),
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)]),
                                        ),
                                        child: Image.asset(
                                          moodAsset(character, bedtime ? 'happy' : 'sad'),
                                          cacheWidth: 520,
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, _, _) => Image.asset(
                                            moodAsset(character, ''),
                                            cacheWidth: 520,
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  PopIn(
                                    delay: 120,
                                    child: Text(
                                      bedtime ? '🌙  $title' : title,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  PopIn(
                                    delay: 200,
                                    child: Text(
                                      line,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xE6FFFFFF),
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (until != null && state != 'TIME_UP') ...[
                                    const SizedBox(height: 10),
                                    PopIn(
                                      delay: 260,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0x26FFFFFF),
                                          borderRadius: BorderRadius.circular(24),
                                        ),
                                        child: _Countdown(until, size: 52),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 22),
                                  PopIn(
                                    delay: 340,
                                    child: _Ideas(
                                      bedtime
                                          ? 'Sleep well${name.isEmpty ? '' : ', $name'}! 💤'
                                          : 'Time for something fun offline!',
                                      bedtime
                                          ? const ['📖 A bedtime story', '🧸 Cuddle time', '💭 Sweet dreams']
                                          : _ideas,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _GlassButton('📞  Call $who', () {
                                HapticFeedback.lightImpact();
                                GoplayLock.dial(s['parentPhone'] as String?);
                              }),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _GlassButton('🚨  Emergency', () {
                                HapticFeedback.lightImpact();
                                GoplayLock.dial('123');
                              }),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _ideas = [
    '🎨 Draw your hero',
    '📚 Read a story',
    '⚽ Play outside',
    '🧱 Build something',
    '🧩 Do a puzzle',
    '🌱 Water a plant',
  ];
}

/// A glass card with a title and idea chips that change every few seconds.
class _Ideas extends StatefulWidget {
  final String title;
  final List<String> ideas;
  const _Ideas(this.title, this.ideas);

  @override
  State<_Ideas> createState() => _IdeasState();
}

class _IdeasState extends State<_Ideas> {
  int start = 0;
  Timer? t;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 6), (_) {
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
    final n = widget.ideas.length;
    final shown = [for (var i = 0; i < math.min(3, n); i++) widget.ideas[(start + i) % n]];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0x26FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x40FFFFFF)),
      ),
      child: Column(
        children: [
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            child: Wrap(
              key: ValueKey(start),
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final x in shown)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                    child: Text(
                      x,
                      style: const TextStyle(color: Color(0xFF2B2E6B), fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The big "9:12:40". Only these digits redraw every second (not the whole screen),
/// and the clock stops while the lock screen is hidden.
class _Countdown extends StatefulWidget {
  final int untilMs;
  final double size;
  const _Countdown(this.untilMs, {required this.size});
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
          color: Colors.white,
          fontSize: widget.size,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Soft dots in the sky (stars at night), always in the same places.
class _Sky extends CustomPainter {
  final bool night;
  _Sky({required this.night});

  static const _spots = [
    (0.10, 0.08, 2.6),
    (0.77, 0.06, 3.0),
    (0.54, 0.12, 1.8),
    (0.90, 0.18, 2.4),
    (0.22, 0.20, 1.8),
    (0.06, 0.36, 2.0),
    (0.93, 0.42, 1.8),
    (0.30, 0.50, 1.6),
    (0.72, 0.56, 2.2),
    (0.12, 0.66, 1.8),
    (0.86, 0.72, 1.6),
    (0.46, 0.78, 2.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = night ? const Color(0x99FFFFFF) : const Color(0x33FFFFFF);
    for (final (x, y, r) in _spots) {
      canvas.drawCircle(Offset(x * size.width, y * size.height), night ? r : r * 3, p);
    }
  }

  @override
  bool shouldRepaint(_Sky old) => old.night != night;
}

class _GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _GlassButton(this.label, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x2EFFFFFF),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0x66FFFFFF), width: 1.5),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: SizedBox(
        height: 58,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800),
          ),
        ),
      ),
    ),
  );
}
