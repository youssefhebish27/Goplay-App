// S-01 Splash: the real GoPlay logo builds itself piece by piece (play shape, swoosh, the running kid,
// the star, the letters), ends as the exact logo with a shine, then the tagline slides in.
// First launch: S-02 Choose language → onboarding. After that: a logged-in parent goes straight back in,
// anyone else lands on "I'm a parent / I'm a child". Settings → Start over brings the first launch back.
// A phone left in Child Mode opens Child Mode again (only the PIN leaves it).
// A connected child phone opens its own screens instead (C-02, or the child's screen).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../guard.dart';
import '../lang.dart';
import '../setup.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'child_hub_screen.dart';
import 'child_mode_screens.dart';
import 'child_screens.dart';
import 'login_screens.dart';
import 'protect_screen.dart';
import 'start_screens.dart';

/// One layer of the logo: its picture in assets/splash and where it sits in the logo's 760 × 600 box.
typedef _Part = (String name, double l, double t, double r, double b);

// The layers are cut from the real logo (docs/assets/illustrations/logo.png), so together they make it exactly.
const _base = ('base', 222.0, 18.0, 592.0, 397.0); // the play shape, empty
const _swoosh = ('swoosh', 340.0, 136.0, 598.0, 362.0);
const _kid = ('kid', 275.0, 91.0, 494.0, 349.0);
const _star = ('star', 469.0, 4.0, 579.0, 153.0);
const _rays = ('rays', 450.0, 23.0, 641.0, 95.0);
const _letters = <_Part>[
  ('G', 60, 396, 236, 574),
  ('o', 222, 430, 342, 569),
  ('P', 327, 397, 460, 569),
  ('l', 433, 401, 516, 568),
  ('a', 493, 433, 607, 567),
  ('y', 572, 431, 701, 597),
];
const _starCenter = Offset(524, 80);

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await Lang.load(); // the saved language (or the phone's own, the first time)
    Setup.reset();
    // the first time the logo plays slowly; after that it's a short hello
    if (await Store.get('onboarded') == '1') anim.duration = const Duration(milliseconds: 2000);
    final next = _decide(); // the phone and the server are asked while the logo plays, not after it
    await _loadPictures(); // all decoded first, so the animation starts smooth
    await anim.forward();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final go = await next;
    if (mounted) await go();
  }

  /// Where the app opens (S-01). Returns the step to take once the logo has played.
  Future<Future<void> Function()> _decide() async {
    final link = await ChildLink.load(); // this phone is a connected child phone
    if (link != null) await Guard.refreshServer(link.deviceToken); // the laptop's address may have changed
    final reset = AppLink.resetToken(await AppLink.initial()); // opened from the reset email (P-04m)
    if (reset != null) return () async => goTo(context, NewPasswordScreen(token: reset)); // P-05
    if (link == null) {
      await Store.remove('childPhone'); // not connected any more: the app starts like new
      // a parent who logged in before goes straight back in (Home, or the setup step they stopped at)
      await Api.loadToken();
      if (Api.token != null) {
        try {
          final home = await Api.home(); // the account and the whole Home screen in one request
          HomeData.ready = home;
          final me = home.me;
          Setup.reset();
          final kid = await ChildModeKid.saved(); // the app was closed in Child Mode: back to Child Mode
          if (kid != null) return () async => goTo(context, childModeStart(kid));
          return () => openStep(context, me);
        } on ApiError catch (e) {
          if (e.status == 401 || e.status == 404) await Api.logout(); // password changed / account gone
        } catch (_) {
          // no server right now: start from the beginning
        }
      }
      Api.warmUp(); // not logged in: the connection is open before the first form
      final seen = await Store.get('onboarded') == '1';
      return () async => goTo(context, seen ? const WelcomeScreen() : const LanguageScreen());
    }
    // child phone: protection not finished → C-02 · finished → the child's screen
    final s = await Guard.permissions();
    final ready = guardKeys.every((k) => s[k] == true);
    return () async => goTo(context, heroFirst(link, (l) => ready ? ChildReadyScreen(l) : ProtectScreen(l)));
  }

  Future<void> _loadPictures() async {
    if (!mounted) return;
    final names = ['full', _base.$1, _swoosh.$1, _kid.$1, _star.$1, _rays.$1, for (final l in _letters) l.$1];
    await Future.wait([for (final n in names) precacheImage(AssetImage('assets/splash/$n.png'), context)]);
  }

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, _) {
          final v = anim.value;
          final glow = const Interval(0, 0.3).transform(v);
          return Stack(
            children: [
              // the soft warm glow behind the logo
              Positioned.fill(
                child: Opacity(
                  opacity: glow,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(radius: 0.7, colors: [Color(0xFFFFF0D9), Color(0x00FBF8F3)]),
                    ),
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: math.min(500, MediaQuery.sizeOf(context).shortestSide * 0.72),
                      child: FittedBox(child: _Logo(v)),
                    ),
                    const SizedBox(height: 30),
                    _Tagline(v),
                  ],
                ),
              ),
              const Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(bottom: 20),
                  child: Text('v1.0', style: TextStyle(fontSize: 12, color: grey)),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// "Pause the Screen. Start the Adventure." — the two halves slide in from both sides.
class _Tagline extends StatelessWidget {
  final double v;
  const _Tagline(this.v);

  Widget _half(String text, double t, double from) => Opacity(
    opacity: t.clamp(0, 1),
    child: Transform.translate(
      offset: Offset(from * (1 - t), 0),
      child: Text(
        text,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final a = const Interval(0.8, 0.92, curve: Curves.easeOutCubic).transform(v);
    final b = const Interval(0.86, 0.98, curve: Curves.easeOutCubic).transform(v);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 6,
      children: [
        _half(tr('Pause the Screen.', 'وقّف الشاشة.'), a, -60),
        _half(tr('Start the Adventure.', 'وابدأ المغامرة.'), b, 60),
      ],
    );
  }
}

/// The logo at animation time [v] (0 → 1). The story:
/// 1. the play shape pops out of a glow · 2. the swoosh draws itself · 3. the kid runs in and jumps into place ·
/// 4. the star spins down into his hand, its rays burst out with sparkles · 5. the letters G o P l a y jump up
/// one by one · 6. the real logo fades in on top (so the end is exactly our logo), one happy bounce and a shine.
class _Logo extends StatelessWidget {
  final double v;
  const _Logo(this.v);

  static double _i(double v, double a, double b, [Curve c = Curves.linear]) => Interval(a, b, curve: c).transform(v);

  /// A layer at its place in the box.
  Widget _at(_Part p, Widget Function(Widget img) wrap, {Color? tint}) {
    final (name, l, t, r, b) = p;
    return Positioned(
      left: l,
      top: t,
      child: wrap(
        Image.asset(
          'assets/splash/$name.png',
          width: r - l,
          height: b - t,
          color: tint, // one flat colour (the running kid outside the play shape)
          colorBlendMode: tint == null ? null : BlendMode.srcIn,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 1. play shape
    final pop = _i(v, 0, 0.26, Curves.elasticOut);
    final popFade = _i(v, 0, 0.04);
    final glow = _i(v, 0.02, 0.3, Curves.easeOut);
    // 2. swoosh
    final draw = _i(v, 0.1, 0.28, Curves.easeInOutCubic);
    // 3. kid
    final run = _i(v, 0.14, 0.46, Curves.easeOutQuad);
    final hop = math.sin(math.pi * 3 * run).abs() * (1 - run);
    final land = math.sin(math.pi * _i(v, 0.46, 0.54));
    // 4. star + rays + sparkles
    final star = _i(v, 0.4, 0.64, Curves.elasticOut);
    final starFade = _i(v, 0.4, 0.44);
    final rays = _i(v, 0.54, 0.66, Curves.easeOutBack);
    final burst = _i(v, 0.52, 0.8);
    // 6. the real logo on top, bounce, shine
    final real = _i(v, 0.88, 0.95);
    final bounce = math.sin(math.pi * _i(v, 0.86, 0.96));
    final shine = _i(v, 0.9, 1, Curves.easeInOut);

    Widget kid(Color? tint) => _at(
      _kid,
      tint: tint,
      (img) => Opacity(
        opacity: _i(v, 0.14, 0.18),
        child: Transform.translate(
          offset: Offset(-620 * (1 - run), 70 * (1 - run) - 90 * hop),
          child: Transform.scale(
            scaleX: 1 + 0.06 * land,
            scaleY: 1 - 0.08 * land,
            alignment: Alignment.bottomCenter,
            child: Transform.rotate(angle: 0.14 * math.sin(run * math.pi * 6) * (1 - run), child: img),
          ),
        ),
      ),
    );

    return Transform.scale(
      scale: 1 + 0.05 * bounce,
      child: SizedBox(
        width: 760,
        height: 600,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // soft glow ring behind the play shape
            Positioned(
              left: 407 - 330,
              top: 208 - 330,
              child: Opacity(
                opacity: (glow * (1 - 0.6 * real)).clamp(0, 1),
                child: Transform.scale(
                  scale: 0.4 + 0.6 * glow,
                  child: Container(
                    width: 660,
                    height: 660,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: [Color(0x553FB8F5), Color(0x223FD8C0), Color(0x00FBF8F3)]),
                    ),
                  ),
                ),
              ),
            ),
            kid(blue),
            _at(
              _base,
              (img) => Opacity(
                opacity: popFade,
                child: Transform.rotate(
                  angle: -0.45 * (1 - pop),
                  child: Transform.scale(scale: 0.15 + 0.85 * pop, child: img),
                ),
              ),
            ),
            _at(
              _swoosh,
              (img) => ClipRect(
                child: Align(alignment: Alignment.bottomLeft, widthFactor: draw, child: img),
              ),
            ),
            // the part of the kid inside the play shape is white; outside it he is the blue copy drawn under the shape
            Positioned.fill(
              child: ClipPath(
                clipper: const _PlayShape(),
                child: Stack(clipBehavior: Clip.none, children: [kid(null)]),
              ),
            ),
            _at(
              _rays,
              (img) => Opacity(
                opacity: rays.clamp(0, 1),
                child: Transform.scale(scale: rays, alignment: const FractionalOffset(0.39, 0.79), child: img),
              ),
            ),
            _at(
              _star,
              (img) => Opacity(
                opacity: starFade,
                child: Transform.translate(
                  offset: Offset(240 * (1 - star), -300 * (1 - star)),
                  child: Transform.rotate(
                    angle: 3.2 * (1 - star),
                    child: Transform.scale(scale: 0.2 + 0.8 * star, child: img),
                  ),
                ),
              ),
            ),
            // 5. letters: each jumps up from below and wobbles into place
            for (var i = 0; i < _letters.length; i++)
              () {
                final s = 0.44 + i * 0.05;
                final up = _i(v, s, s + 0.16, Curves.easeOutCubic);
                final jelly = _i(v, s, s + 0.26, Curves.elasticOut);
                return _at(
                  _letters[i],
                  (img) => Opacity(
                    opacity: _i(v, s, s + 0.05),
                    child: Transform.translate(
                      offset: Offset(0, 170 * (1 - up)),
                      child: Transform.scale(
                        scaleX: 0.3 + 0.7 * jelly,
                        scaleY: 0.3 + 0.7 * jelly,
                        alignment: Alignment.bottomCenter,
                        child: img,
                      ),
                    ),
                  ),
                );
              }(),
            // 6. the real logo fades in on top, with a light shine passing over it
            Positioned.fill(
              child: Opacity(
                opacity: real,
                child: ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (rect) {
                    final p = -0.3 + 1.6 * shine;
                    double c(double x) => x.clamp(0.0, 1.0);
                    return LinearGradient(
                      begin: const Alignment(-1, -0.4),
                      end: const Alignment(1, 0.4),
                      colors: const [Color(0x00FFFFFF), Color(0x88FFFFFF), Color(0x00FFFFFF)],
                      stops: [c(p - 0.1), c(p), c(p + 0.1)],
                    ).createShader(rect);
                  },
                  child: Image.asset('assets/splash/full.png', width: 760, height: 600, gaplessPlayback: true),
                ),
              ),
            ),
            // sparkles when the star lands
            if (burst > 0 && burst < 1)
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _Sparkles(burst))),
              ),
          ],
        ),
      ),
    );
  }
}

/// The outline of the play shape in the logo's box.
class _PlayShape extends CustomClipper<Path> {
  const _PlayShape();

  // dart format off
  static const _points = [
    Offset(238, 47), Offset(228, 65), Offset(223, 84), Offset(222, 323), Offset(225, 339), Offset(232, 356),
    Offset(238, 365), Offset(257, 383), Offset(279, 393), Offset(309, 396), Offset(340, 390), Offset(398, 371),
    Offset(460, 345), Offset(523, 313), Offset(558, 288), Offset(581, 261), Offset(589, 244), Offset(591, 223),
    Offset(573, 181), Offset(553, 161), Offset(462, 99), Offset(346, 31), Offset(316, 19), Offset(288, 18),
    Offset(272, 22), Offset(255, 31),
  ];
  // dart format on

  @override
  Path getClip(Size size) => Path()..addPolygon(_points, true);

  @override
  bool shouldReclip(_PlayShape old) => false;
}

/// Little stars and dots flying out of the star's spot and fading.
class _Sparkles extends CustomPainter {
  final double t;
  _Sparkles(this.t);

  static const _colors = [Color(0xFFFFC83D), Color(0xFF2EC4B6), Color(0xFF1E88E5), Color(0xFFFF8A3D)];

  @override
  void paint(Canvas canvas, Size size) {
    final ease = Curves.easeOutCubic.transform(t);
    final paint = Paint();
    for (var i = 0; i < 16; i++) {
      final angle = i * math.pi * 2 / 16 + (i.isEven ? 0.15 : -0.1);
      final dist = 50 + (i.isEven ? 230 : 160) * ease;
      final c = _starCenter + Offset(math.cos(angle), math.sin(angle)) * dist;
      paint.color = _colors[i % 4].withValues(alpha: (1 - t).clamp(0, 1));
      final r = (i.isEven ? 16 : 9) * (1 - 0.6 * t);
      if (i % 3 == 0) {
        canvas.drawCircle(c, r * 0.5, paint);
      } else {
        // four-point sparkle
        final path = Path()
          ..moveTo(c.dx, c.dy - r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
          ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Sparkles old) => old.t != t;
}
