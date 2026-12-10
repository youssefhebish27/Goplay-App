// C-01h "Pick your hero": the child (not the parent) picks his character the first time he opens GoPlay,
// on his own phone after it connects, or in Child Mode on the parent's phone.
// Swipe (or tap the arrows) between the 6 heroes → "Sunny is my hero!" → a short celebration → next screen.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../fun.dart';
import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';

class HeroPickScreen extends StatefulWidget {
  final String childName;

  /// Saves the pick on the server (child phone: device token · Child Mode: parent token).
  final Future<void> Function(String character) save;

  /// Where to go after the celebration, with the picked hero.
  final Widget Function(String character) next;

  const HeroPickScreen({required this.childName, required this.save, required this.next, super.key});

  @override
  State<HeroPickScreen> createState() => _HeroPickScreenState();
}

class _HeroPickScreenState extends State<HeroPickScreen> {
  final keys = heroes.keys.toList();
  final pages = PageController(viewportFraction: 0.66);
  int index = 0;
  bool busy = false, picked = false;

  String get current => keys[index];
  (String, String, Color) get hero => heroes[current]!;
  String get heroName => Lang.ar ? hero.$2 : hero.$1;

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  void _go(int i) => pages.animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  Future<void> _pick() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.save(current);
      HapticFeedback.mediumImpact();
      setState(() => picked = true);
      await Future<void>.delayed(const Duration(milliseconds: 2300)); // time to enjoy the confetti
      if (mounted) goTo(context, widget.next(current));
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false, // the hero is picked once; Back does nothing
    child: Scaffold(
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [hero.$3.withValues(alpha: 0.22), cream],
          ),
        ),
        child: SafeArea(child: PhoneWidth(child: picked ? _celebrate() : _picker())),
      ),
    ),
  );

  Widget _picker() => Column(
    children: [
      const SizedBox(height: 28),
      Text(
        tr('Hi ${widget.childName}! 👋', 'أهلًا ${widget.childName}! 👋'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 6),
      Text(
        tr('Pick your hero. They go on every adventure with you!', 'اختار بطلك. هيكون معاك في كل مغامرة!'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16, color: grey, fontWeight: FontWeight.w600),
      ),
      Expanded(
        child: PageView.builder(
          controller: pages,
          itemCount: keys.length,
          onPageChanged: (i) {
            HapticFeedback.selectionClick();
            setState(() => index = i);
          },
          itemBuilder: (_, i) => AnimatedBuilder(
            animation: pages,
            builder: (_, child) {
              final page = pages.hasClients && pages.position.haveDimensions ? pages.page! : index.toDouble();
              final d = (page - i).abs().clamp(0.0, 1.0);
              return Transform.scale(
                scale: 1 - d * 0.28,
                child: Opacity(opacity: 1 - d * 0.5, child: child),
              );
            },
            child: GestureDetector(
              onTap: () => i == index ? null : _go(i),
              // the hero in the middle floats gently, like he's waiting to be picked
              child: i == index
                  ? Bob(height: 10, child: _HeroBubble(keys[i], size: 240))
                  : _HeroBubble(keys[i], size: 240),
            ),
          ),
        ),
      ),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: Text(
          heroName,
          key: ValueKey(current),
          style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color.lerp(hero.$3, navy, 0.35)),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _Arrow(Icons.chevron_left, index == 0 ? null : () => _go(index - 1)),
          const SizedBox(width: 10),
          for (var i = 0; i < keys.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == index ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(color: i == index ? hero.$3 : line, borderRadius: BorderRadius.circular(4)),
            ),
          const SizedBox(width: 10),
          _Arrow(Icons.chevron_right, index == keys.length - 1 ? null : () => _go(index + 1)),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
        child: SizedBox(
          width: double.infinity,
          height: 60,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: hero.$3,
              foregroundColor: navy,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: busy ? null : _pick,
            child: busy
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: navy))
                : Text(
                    tr('⭐ $heroName is my hero!', '⭐ $heroName هو بطلي!'),
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                  ),
          ),
        ),
      ),
    ],
  );

  Widget _celebrate() => Stack(
    children: [
      Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.3, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (_, s, child) => Transform.scale(scale: s, child: child),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // a ring of light that grows and fades behind the hero
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 1200),
                    curve: Curves.easeOut,
                    builder: (_, v, _) => Container(
                      width: 240 + 90 * v,
                      height: 240 + 90 * v,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: hero.$3.withValues(alpha: 0.6 * (1 - v)), width: 10),
                      ),
                    ),
                  ),
                  Bob(height: 8, child: _HeroBubble(current, size: 260)),
                ],
              ),
            ),
            const SizedBox(height: 22),
            PopIn(
              delay: 250,
              child: Text(
                tr('Great choice! 🎉', 'اختيار جامد! 🎉'),
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: navy),
              ),
            ),
            const SizedBox(height: 6),
            PopIn(
              delay: 420,
              child: Text(
                tr('You and $heroName are a team now.', 'إنت و$heroName بقيتوا فريق.'),
                style: const TextStyle(fontSize: 17, color: grey, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
      const Positioned.fill(child: Confetti()),
    ],
  );
}

/// The hero on a soft glow in his colour.
class _HeroBubble extends StatelessWidget {
  final String character;
  final double size;
  const _HeroBubble(this.character, {required this.size});

  @override
  Widget build(BuildContext context) {
    final color = heroes[character]!.$3;
    return Center(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.08),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0.08)]),
        ),
        child: Image.asset(characterAsset(character), cacheWidth: 600, fit: BoxFit.contain),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _Arrow(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: onTap == null ? Colors.transparent : Colors.white,
    shape: const CircleBorder(),
    child: IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: onTap == null ? line : navy),
    ),
  );
}
