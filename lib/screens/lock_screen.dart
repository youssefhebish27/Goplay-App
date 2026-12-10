import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:goplay_lock/goplay_lock.dart';

/// C-06b "Mum locked your phone" (and the other lock reasons), drawn over every app.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  Map<String, dynamic> s = {};
  StreamSubscription? sub;

  @override
  void initState() {
    super.initState();
    GoplayLock.state().then((v) => mounted ? setState(() => s = v) : null);
    sub = GoplayLock.events().listen((e) {
      if (e['type'] == 'state') setState(() => s = Map<String, dynamic>.from(e));
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final who = (s['kidsCallMe'] as String?) ?? 'Mum';
    final state = s['state'] as String?;
    final until = s['until'] is int ? s['until'] as int : null;
    if (state == 'SCHEDULE') return PopScope(canPop: false, child: _bedtime(who, until));
    final (title, line) = switch (state) {
      'TIME_UP' => ("Time's up for today", 'See you tomorrow'),
      'SCHEDULE' => ('${s['name'] ?? 'Quiet'} time', 'It opens in'),
      _ => ('$who locked your phone', until == null ? 'It opens when $who unlocks it' : 'It opens in'),
    };

    return PopScope(
      canPop: false, // Back does nothing
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF5C6CF0), Color(0xFF9B6CF6)],
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Image.asset('assets/k1_sad.png', width: 200),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    line,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 16),
                  ),
                  if (until != null && state != 'TIME_UP') ...[const SizedBox(height: 8), _Countdown(until, size: 60)],
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
                    decoration: BoxDecoration(
                      color: const Color(0x26FFFFFF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0x40FFFFFF)),
                    ),
                    child: const Text(
                      "🍀 Time for a break! Let's do something fun offline.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                  const Spacer(flex: 3),
                  Row(
                    children: [
                      Expanded(child: _GlassButton('📞 Call $who', () => GoplayLock.dial(s['parentPhone'] as String?))),
                      const SizedBox(width: 12),
                      Expanded(child: _GlassButton('🚨 Emergency', () => GoplayLock.dial('123'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: _GlassButton('Open GoPlay', () => GoplayLock.openApp())),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// C-06c Bedtime: night sky, moon-lock icon, "resting until 07:00", the countdown, k1 saying good night.
  Widget _bedtime(String who, int? untilMs) {
    final until = untilMs == null ? null : DateTime.fromMillisecondsSinceEpoch(untilMs);
    String two(int n) => n.toString().padLeft(2, '0');
    final now = DateTime.now();
    final tomorrow = until != null && (until.day != now.day || until.month != now.month);
    final name = (s['childName'] as String?) ?? 'Adam';
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F1C4D), Color(0xFF232C72), Color(0xFF363A90)],
          ),
        ),
        child: CustomPaint(
          painter: _Stars(),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Column(
                children: [
                  Image.asset('assets/bedtime_icon.png', width: 132, height: 132),
                  const SizedBox(height: 18),
                  const Text(
                    'Bedtime',
                    style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    until == null
                        ? 'Your phone is resting'
                        : 'Your phone is resting until ${two(until.hour)}:${two(until.minute)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                  if (untilMs != null) ...[const SizedBox(height: 10), _Countdown(untilMs, size: 64)],
                  const SizedBox(height: 30),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Image.asset('assets/k1_talk.png', width: 130),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: const Color(0xFFD3E1FF), width: 3),
                          ),
                          child: Text(
                            'Sleep well, $name! See you ${tomorrow ? 'tomorrow' : 'soon'} 💤',
                            style: const TextStyle(
                              color: Color(0xFF0F1C4D),
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Expanded(child: _GlassButton('📞 Call $who', () => GoplayLock.dial(s['parentPhone'] as String?))),
                      const SizedBox(width: 12),
                      Expanded(child: _GlassButton('🆘 Emergency', () => GoplayLock.dial('123'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: _GlassButton('Open GoPlay', () => GoplayLock.openApp())),
                ],
              ),
            ),
          ),
        ),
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
        style: TextStyle(color: Colors.white, fontSize: widget.size, fontWeight: FontWeight.w900, letterSpacing: 1),
      ),
    );
  }
}

/// A few soft stars on the night sky (same places every time).
class _Stars extends CustomPainter {
  static const _spots = [
    (0.10, 0.11, 2.6),
    (0.77, 0.08, 3.0),
    (0.54, 0.14, 1.8),
    (0.87, 0.21, 2.4),
    (0.23, 0.24, 1.8),
    (0.06, 0.40, 2.0),
    (0.92, 0.46, 1.8),
    (0.33, 0.52, 1.6),
    (0.70, 0.60, 2.2),
    (0.15, 0.68, 1.8),
    (0.85, 0.74, 1.6),
    (0.45, 0.80, 2.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x88FFFFFF);
    for (final (x, y, r) in _spots) {
      canvas.drawCircle(Offset(x * size.width, y * size.height), r, p);
    }
  }

  @override
  bool shouldRepaint(_Stars old) => false;
}

class _GlassButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _GlassButton(this.label, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0x26FFFFFF),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0x55FFFFFF)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SizedBox(
        height: 54,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ),
  );
}
