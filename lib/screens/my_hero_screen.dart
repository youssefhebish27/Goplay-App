// C-08 My hero (child settings, from the ⚙ on the Hub): the child changes their hero any time.
// The big hero in the middle changes face when tapped (happy → surprised → happy); the 6 heroes below.
// "Hero voice" is shown as coming soon. Saving updates the server, this phone and the lock screen.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../fun.dart';
import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';

class MyHeroScreen extends StatefulWidget {
  final ChildLink link;
  final String? current;
  const MyHeroScreen(this.link, {super.key, this.current});

  @override
  State<MyHeroScreen> createState() => _MyHeroScreenState();
}

class _MyHeroScreenState extends State<MyHeroScreen> {
  late String pick = widget.current ?? characters.first;
  int mood = 0; // 0 happy · 1 surprised
  bool busy = false, saved = false;

  (String, String, Color) get hero => heroes[pick]!;
  String get name => Lang.ar ? hero.$2 : hero.$1;
  bool get changed => pick != widget.current;

  Future<void> _save() async {
    if (!changed) return Navigator.of(context).pop();
    setState(() => busy = true);
    try {
      await Api.childPickHero(widget.link.deviceToken, pick);
      await widget.link.withCharacter(pick).save();
      HapticFeedback.mediumImpact();
      if (!mounted) return;
      setState(() => saved = true);
      await Future<void>.delayed(const Duration(milliseconds: 1600));
      if (mounted) Navigator.of(context).pop(pick);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, e.friendly, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = hero.$3;
    return Scaffold(
      body: Stack(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 400),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.withValues(alpha: 0.35), const Color(0xFFF7F9FC)],
              ),
            ),
          ),
          SafeArea(
            child: PhoneWidth(
              child: Column(
                children: [
                  TopBar(tr('My hero', 'بطلي'), onBack: () => Navigator.of(context).pop()),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      children: [
                        // the big hero: tap to make a face
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => mood = 1 - mood);
                          },
                          child: SizedBox(
                            height: 230,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 400),
                                  width: 210,
                                  height: 210,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0)],
                                    ),
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 280),
                                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                                  child: Bob(
                                    key: ValueKey('$pick$mood'),
                                    height: 8,
                                    child: Image.asset(
                                      'assets/characters/${pick}_${mood == 0 ? 'happy' : 'surprised'}.webp',
                                      height: 210,
                                      cacheHeight: 520,
                                      errorBuilder: (_, _, _) => heroPicture(pick, 200),
                                    ),
                                  ),
                                ),
                                if (saved) const Positioned.fill(child: IgnorePointer(child: Confetti())),
                              ],
                            ),
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: Text(
                            saved ? tr('$name is your hero! 🎉', '$name بقى بطلك! 🎉') : name,
                            key: ValueKey('$pick$saved'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: navy),
                          ),
                        ),
                        Text(
                          tr('Tap me! 👆', 'دوس عليّا! 👆'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: grey, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 18),
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          children: [
                            for (final (i, k) in characters.indexed)
                              PopIn(
                                delay: 40 * i,
                                child: Pressable(
                                  onTap: busy
                                      ? null
                                      : () {
                                          HapticFeedback.selectionClick();
                                          setState(() {
                                            pick = k;
                                            mood = 0;
                                          });
                                        },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(22),
                                      border: Border.all(
                                        color: k == pick ? heroes[k]!.$3 : Colors.transparent,
                                        width: 3,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: k == pick
                                              ? heroes[k]!.$3.withValues(alpha: 0.35)
                                              : const Color(0x0D0B1B3F),
                                          blurRadius: 14,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      children: [
                                        Expanded(child: heroPicture(k, 80)),
                                        Text(
                                          Lang.ar ? heroes[k]!.$2 : heroes[k]!.$1,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: navy,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                          child: Row(
                            children: [
                              const Text('🔊', style: TextStyle(fontSize: 24)),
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
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1ECFF),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  tr('Coming soon', 'قريبًا'),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF5B45D9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: BigButton(
                      changed ? tr('$name is my hero!', '$name هو بطلي!') : tr('Done', 'تمام'),
                      busy: busy,
                      onTap: busy || saved ? null : _save,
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
}
