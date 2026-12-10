// Small moving pieces that make GoPlay feel alive for kids (and smooth for parents):
// Confetti, Bob (a hero floating gently), PopIn (appear with a little bounce, one after another),
// HeroShuffle (the "who will it be?" circle before the child picks a hero), Pressable (shrinks a
// little under the finger) and fadeRoute (a soft fade-and-slide between screens).
// They are cheap: one animation each, no images made at runtime, and they stop when off screen.
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'setup.dart';

/// A short burst of confetti falling from the top. Put it in a Stack over the screen.
class Confetti extends StatefulWidget {
  final Duration duration;
  final int count;
  const Confetti({super.key, this.duration = const Duration(milliseconds: 3200), this.count = 70});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _Piece {
  final double x, delay, speed, size, spin, sway;
  final Color color;
  final bool round;
  _Piece(math.Random r, List<Color> colors)
    : x = r.nextDouble(),
      delay = r.nextDouble() * 0.35,
      speed = 0.75 + r.nextDouble() * 0.6,
      size = 6 + r.nextDouble() * 7,
      spin = (r.nextDouble() - 0.5) * 14,
      sway = 10 + r.nextDouble() * 24,
      color = colors[r.nextInt(colors.length)],
      round = r.nextBool();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  static const colors = [
    Color(0xFFFFC83D),
    Color(0xFF3CC98B),
    Color(0xFFFF6B5E),
    Color(0xFFFF8CC6),
    Color(0xFF1E88E5),
    Color(0xFF9B7BFF),
  ];
  late final c = AnimationController(vsync: this, duration: widget.duration)..forward();
  late final pieces = List.generate(widget.count, (_) => _Piece(math.Random(), colors));

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(painter: _ConfettiPainter(c, pieces), size: Size.infinite),
    ),
  );
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> t;
  final List<_Piece> pieces;
  _ConfettiPainter(this.t, this.pieces) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    for (final s in pieces) {
      final local = ((t.value - s.delay) / (1 - s.delay)).clamp(0.0, 1.0);
      if (local <= 0 || local >= 1) continue;
      final y = -20 + local * s.speed * (size.height + 60);
      final x = s.x * size.width + math.sin(local * 9 + s.x * 6) * s.sway;
      p.color = s.color.withValues(alpha: local > 0.8 ? (1 - local) * 5 : 1);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(local * s.spin);
      if (s.round) {
        canvas.drawCircle(Offset.zero, s.size / 2.4, p);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: s.size, height: s.size * 0.45),
            const Radius.circular(2),
          ),
          p,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => false;
}

/// Floats its child up and down a little, forever (a hero "breathing").
class Bob extends StatefulWidget {
  final Widget child;
  final double height;

  /// Stop floating after this long (the lock screen can stay up for hours: no endless 60 fps).
  /// A tap on the child starts it again for the same time.
  final Duration? stopAfter;
  const Bob({super.key, required this.child, this.height = 8, this.stopAfter});

  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  Timer? rest;

  @override
  void initState() {
    super.initState();
    _go();
  }

  void _go() {
    if (!c.isAnimating) c.repeat(reverse: true);
    final d = widget.stopAfter;
    if (d == null) return;
    rest?.cancel();
    rest = Timer(d, () {
      if (mounted) c.animateTo(0, duration: const Duration(milliseconds: 600), curve: Curves.easeOut); // land softly
    });
  }

  @override
  void dispose() {
    rest?.cancel();
    c.dispose();
    super.dispose();
  }

  @override
  // Own layers: the picture is drawn once and only moved; the screen behind it never redraws.
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: c,
      builder: (_, child) =>
          Transform.translate(offset: Offset(0, -widget.height * Curves.easeInOut.transform(c.value)), child: child),
      child: RepaintBoundary(
        child: widget.stopAfter == null ? widget.child : GestureDetector(onTap: _go, child: widget.child),
      ),
    ),
  );
}

/// Appears with a fade and a small rise, after [delay] (use 0, 80, 160 ms… for a row of items).
class PopIn extends StatefulWidget {
  final Widget child;
  final int delay; // ms
  final double rise;
  const PopIn({super.key, required this.child, this.delay = 0, this.rise = 14});

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  Timer? wait;

  @override
  void initState() {
    super.initState();
    wait = Timer(Duration(milliseconds: widget.delay), () => mounted ? c.forward() : null);
  }

  @override
  void dispose() {
    wait?.cancel();
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (_, child) {
      final v = Curves.easeOutCubic.transform(c.value);
      return Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * widget.rise), child: child),
      );
    },
    child: widget.child,
  );
}

/// "Who will it be?": the 6 heroes take turns in a circle, with a small ? badge.
/// Shown wherever the child has not picked a hero yet.
class HeroShuffle extends StatefulWidget {
  final double radius;
  const HeroShuffle({super.key, this.radius = 30});

  @override
  State<HeroShuffle> createState() => _HeroShuffleState();
}

class _HeroShuffleState extends State<HeroShuffle> {
  final keys = heroes.keys.toList();
  int i = 0;
  Timer? t;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(
      const Duration(milliseconds: 1300),
      (_) => mounted ? setState(() => i = (i + 1) % keys.length) : null,
    );
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.radius, key = keys[i], color = heroes[key]!.$3;
    return SizedBox(
      width: r * 2,
      height: r * 2,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0.10)]),
            ),
          ),
          ClipOval(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: child),
              ),
              child: Image.asset(
                characterAsset(key),
                key: ValueKey(key),
                width: r * 2,
                height: r * 2,
                cacheWidth: (r * 4).round().clamp(64, 600),
                fit: BoxFit.contain,
              ),
            ),
          ),
          if (r >= 22)
            Positioned(
              right: -r * 0.04,
              bottom: -r * 0.04,
              child: Container(
                width: r * 0.62,
                height: r * 0.62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF7A63EE),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: r * 0.06),
                ),
                child: Text(
                  '?',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: r * 0.34, height: 1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shrinks a little while pressed (cards and tiles feel like buttons).
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: widget.onTap == null ? null : (_) => setState(() => down = true),
    onTapUp: widget.onTap == null ? null : (_) => setState(() => down = false),
    onTapCancel: widget.onTap == null ? null : () => setState(() => down = false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: down ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// A soft fade with a small slide, used for every screen change (lighter than the default zoom).
Route<T> fadeRoute<T>(Widget screen) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 280),
  reverseTransitionDuration: const Duration(milliseconds: 220),
  pageBuilder: (_, _, _) => screen,
  transitionsBuilder: (_, a, _, child) {
    final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  },
);
