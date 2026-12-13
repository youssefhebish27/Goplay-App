// C-08 My hero (the child's own settings, from the hub): the child changes their hero any time.
// A big round hero on top (tap it: it jumps), a short line about the hero, then the 6 heroes
// as round cards. "Hero voice" is coming soon. Works on the child's phone and in Child Mode
// ([save] says where the pick goes). Phones: one column. Tablets and landscape: hero left, grid right.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../fun.dart';
import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';

/// One line about each hero, so the child picks a friend, not just a picture.
const _about = {
  'k1_boy_yellow': ('Always smiling, loves the sun ☀️', 'دايمًا بيضحك وبيحب الشمس ☀️'),
  'k2_boy_green': ('Reads every book he finds 📚', 'بيقرا أي كتاب يلاقيه 📚'),
  'k3_boy_red': ('Fast, funny and full of jokes ⚡', 'سريع ودمه خفيف ⚡'),
  'k4_girl_pink': ('Kind and loves drawing 🎨', 'طيبة وبتحب الرسم 🎨'),
  'k5_girl_yellow': ('Laughs the loudest 😄', 'ضحكتها عالية 😄'),
  'k6_girl_purple': ('Loves the moon and the stars 🌙', 'بتحب القمر والنجوم 🌙'),
};

class MyHeroScreen extends StatefulWidget {
  final String? current;
  final Future<void> Function(String key) save;
  const MyHeroScreen({super.key, this.current, required this.save});

  @override
  State<MyHeroScreen> createState() => _MyHeroScreenState();
}

class _MyHeroScreenState extends State<MyHeroScreen> {
  late String pick = widget.current ?? characters.first;
  bool busy = false, saved = false;
  int hops = 0; // each tap: a little jump

  (String, String, Color) get hero => heroes[pick]!;
  String get name => Lang.ar ? hero.$2 : hero.$1;
  bool get changed => pick != widget.current;

  Future<void> _save() async {
    if (!changed) return Navigator.of(context).pop();
    setState(() => busy = true);
    try {
      await widget.save(pick);
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() => saved = true);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (mounted) Navigator.of(context).pop(pick);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, e.friendly, error: true);
      }
    }
  }

  void _choose(String k) {
    if (busy || saved) return;
    HapticFeedback.selectionClick();
    setState(() {
      pick = k;
      hops++;
    });
  }

  double? warmed;

  /// Get all six big pictures ready once, so switching heroes never waits for a picture.
  void _warm(double size) {
    if (warmed == size) return;
    warmed = size;
    final w = (size * 2.5).round().clamp(64, 480);
    for (final k in characters) {
      precacheImage(ResizeImage(AssetImage('assets/characters/$k.png'), width: w), context);
    }
  }

  Widget _bigHero(double size) {
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _warm(size) : null);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => hops++);
      },
      child: SizedBox(
        width: size + 24,
        height: size + 24,
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (c, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(a), child: c),
              ),
              child: KeyedSubtree(
                key: ValueKey(pick),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(hops),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 650),
                  builder: (_, v, child) {
                    final up = math.sin(v * math.pi) * size * 0.10; // up and down
                    final tilt = math.sin(v * math.pi * 3) * 0.06 * (1 - v); // a little wiggle
                    return Transform.translate(
                      offset: Offset(0, -up),
                      child: Transform.rotate(angle: tilt, child: child),
                    );
                  },
                  child: HeroFace(pick, size: size, glow: hero.$3),
                ),
              ),
            ),
            if (saved) const Positioned.fill(child: IgnorePointer(child: Confetti())),
          ],
        ),
      ),
    );
  }

  Widget _title() => Column(
    children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: Text(
          saved ? tr('$name is your hero! 🎉', '$name بقى بطلك! 🎉') : name,
          key: ValueKey('$pick$saved'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        Lang.ar ? _about[pick]!.$2 : _about[pick]!.$1,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, color: grey, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 2),
      Text(
        tr('Tap ${hero.$1} to say hi 👆', 'دوس على $name 👆'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12.5, color: grey.withValues(alpha: 0.8), fontWeight: FontWeight.w700),
      ),
    ],
  );

  Widget _grid(double width) {
    const gap = 12.0;
    const cols = 3;
    final cell = (width - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final (i, k) in characters.indexed)
          SizedBox(
            width: cell,
            child: PopIn(
              delay: 40 * i,
              child: Pressable(
                onTap: () => _choose(k),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
                  decoration: BoxDecoration(
                    color: k == pick ? heroes[k]!.$3.withValues(alpha: 0.14) : Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: k == pick ? heroes[k]!.$3 : const Color(0xFFE8EDF4), width: 2.5),
                  ),
                  child: Column(
                    children: [
                      HeroFace(k, size: math.min(cell - 24, 96)),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              Lang.ar ? heroes[k]!.$2 : heroes[k]!.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w900, color: navy, fontSize: 14),
                            ),
                          ),
                          if (k == pick) ...[
                            const SizedBox(width: 4),
                            Icon(Icons.check_circle_rounded, size: 16, color: heroes[k]!.$3),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _voice() => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFFF1ECFF), borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.record_voice_over_rounded, color: Color(0xFF5B45D9)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Hero voice', 'صوت البطل'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
              ),
              Text(
                tr('$name will talk to you!', '$name هيكلّمك!'),
                style: const TextStyle(fontSize: 13, color: grey, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(color: const Color(0xFFF1ECFF), borderRadius: BorderRadius.circular(10)),
          child: Text(
            tr('Coming soon', 'قريبًا'),
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFF5B45D9)),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final color = hero.$3;
    return Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, 0.72)!, const Color(0xFFF7F9FC)],
            stops: const [0, 0.55],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              TopBar(tr('My hero', 'بطلي'), onBack: () => Navigator.of(context).pop()),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth > box.maxHeight && box.maxWidth >= 560;
                    if (wide) {
                      final side = math.min(box.maxWidth * 0.36, box.maxHeight - 120);
                      return Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Center(
                              child: SingleChildScrollView(
                                child: Column(mainAxisSize: MainAxisSize.min, children: [_bigHero(side), _title()]),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 5,
                            child: LayoutBuilder(
                              builder: (context, b) => ListView(
                                padding: const EdgeInsets.fromLTRB(8, 8, 24, 16),
                                children: [_grid(b.maxWidth - 32), const SizedBox(height: 14), _voice()],
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    final w = math.min(box.maxWidth, 560.0);
                    final big = math.min(w * 0.52, box.maxHeight * 0.30).clamp(130.0, 260.0);
                    return Center(
                      child: SizedBox(
                        width: w,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                          children: [
                            Center(child: _bigHero(big)),
                            _title(),
                            const SizedBox(height: 18),
                            _grid(w - 40),
                            const SizedBox(height: 14),
                            _voice(),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: BigButton(
                      changed ? tr('$name is my hero!', '$name هو بطلي!') : tr('Done', 'تمام'),
                      busy: busy,
                      onTap: busy || saved ? null : _save,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
