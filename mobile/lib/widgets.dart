// Small pieces used by several screens.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'lang.dart';
import 'fun.dart';
import 'theme.dart';

/// The blue bars + "Step 2 of 4" (first setup: child, screen time, rewards, connect).
class StepBar extends StatelessWidget {
  final int step, total;
  const StepBar(this.step, {super.key, this.total = 4});

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 560), // the same width on every step, also on wide screens
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
    child: Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: i < step ? blue : const Color(0xFFDDE3EA),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          tr('Step $step of $total', 'الخطوة $step من $total'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: grey),
        ),
      ],
    ),
  );
}

/// A label, a white text box, and the red error under it (x screens).
class Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hint, help, error;
  final bool obscure;
  final VoidCallback? onEye;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final TextDirection? textDirection;
  final ValueChanged<String>? onChanged;
  final bool bad; // red border without a message under it (P-01y: the message is in the banner)
  final IconData? icon; // a small icon at the end of the field (P-03 mail)
  final FocusNode? focus;
  final TextInputAction? action; // the keyboard's Next / Done key (Next jumps to the next field)
  final ValueChanged<String>? onSubmitted;
  const Field(
    this.label,
    this.controller, {
    super.key,
    this.hint,
    this.help,
    this.error,
    this.obscure = false,
    this.onEye,
    this.keyboard,
    this.formatters,
    this.textDirection,
    this.onChanged,
    this.bad = false,
    this.icon,
    this.focus,
    this.action,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final wrong = error != null || bad;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: wrong ? red : line, width: 1.5),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            focusNode: focus,
            autofillHints: null, // no 'Save password to Google?' box over the app
            obscureText: obscure,
            keyboardType: keyboard,
            inputFormatters: formatters,
            textDirection: textDirection,
            onChanged: onChanged,
            textInputAction: action,
            onSubmitted: onSubmitted,
            style: const TextStyle(fontSize: 16, color: navy, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(color: Color(0xFFA9B2BF), fontWeight: FontWeight.w500),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              enabledBorder: border,
              focusedBorder: border.copyWith(borderSide: BorderSide(color: wrong ? red : blue, width: 2)),
              suffixIcon: onEye == null
                  ? (icon == null ? null : Icon(icon, color: grey))
                  : IconButton(
                      onPressed: onEye,
                      icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: grey),
                    ),
            ),
          ),
          if (error != null)
            ErrorLine(error!)
          else if (help != null) ...[
            const SizedBox(height: 5),
            Text(help!, style: const TextStyle(fontSize: 12.5, color: grey)),
          ],
        ],
      ),
    );
  }
}

/// "! Use 2–20 letters" in red.
class ErrorLine extends StatelessWidget {
  final String text;
  const ErrorLine(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_rounded, size: 16, color: red),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 13, color: red, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

/// A rounded chip that can be picked (age group, interests, "Adam calls you").
class Pill extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;
  const Pill(this.text, {super.key, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? blue : Colors.white,
    shape: StadiumBorder(side: BorderSide(color: selected ? blue : line, width: 1.5)),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Text(
          text,
          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: selected ? Colors.white : navy),
        ),
      ),
    ),
  );
}

/// A picture inside the light-blue rounded square (success tick, lock).
class Sticker extends StatelessWidget {
  final String asset;
  final double size;
  const Sticker(this.asset, {super.key, this.size = 112});

  @override
  Widget build(BuildContext context) => Image.asset(asset, width: size, height: size, cacheWidth: 360);
}

/// The 3 × 4 number pad of the PIN screens.
class PinPad extends StatelessWidget {
  final void Function(String digit) onDigit;
  final VoidCallback onDelete;
  const PinPad({super.key, required this.onDigit, required this.onDelete});

  Widget _key(Widget child, VoidCallback? onTap, {bool plain = false}) => SizedBox(
    width: 76,
    height: 64,
    child: Material(
      color: plain ? Colors.transparent : Colors.white,
      elevation: plain ? 0 : 1,
      shadowColor: const Color(0x22000000),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Center(child: child),
      ),
    ),
  );

  Widget _digit(String d) => _key(
    Text(
      d,
      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: navy),
    ),
    () => onDigit(d),
  );

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr, // the pad keeps 1 2 3 from left to right in Arabic too
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ]) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final d in row) ...[_digit(d), if (d != row.last) const SizedBox(width: 18)],
            ],
          ),
          const SizedBox(height: 14),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 76),
            const SizedBox(width: 18),
            _digit('0'),
            const SizedBox(width: 18),
            _key(const Icon(Icons.backspace_outlined, color: navy, size: 26), onDelete, plain: true),
          ],
        ),
      ],
    ),
  );
}

/// The 4 dots over the pad. [wrong] = red.
/// The 4 PIN dots. [busy]: the PIN is being checked or saved, so the dots bounce one after another
/// (in place of a spinner: nothing on the screen moves or jumps).
class PinDots extends StatefulWidget {
  final int filled;
  final bool wrong, busy;
  const PinDots(this.filled, {super.key, this.wrong = false, this.busy = false});

  @override
  State<PinDots> createState() => _PinDotsState();
}

class _PinDotsState extends State<PinDots> with SingleTickerProviderStateMixin {
  late final wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.busy) wave.repeat();
  }

  @override
  void didUpdateWidget(PinDots old) {
    super.didUpdateWidget(old);
    if (widget.busy && !wave.isAnimating) wave.repeat();
    if (!widget.busy && wave.isAnimating) {
      wave
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: AnimatedBuilder(
      animation: wave,
      builder: (_, _) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < 4; i++)
            Transform.translate(
              // each dot jumps a little later than the one before it
              offset: Offset(0, widget.busy ? -7 * _hop((wave.value - i * 0.15) % 1) : 0),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 9),
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < widget.filled || widget.busy ? (widget.wrong ? red : navy) : Colors.transparent,
                  border: Border.all(color: widget.wrong ? red : navy, width: 2.5),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  /// Up and down once in the first 40% of the cycle, then rest.
  static double _hop(double t) => t < 0.4 ? math.sin(t / 0.4 * math.pi) : 0;
}

/// Android back on a first-setup screen closes the app (the next launch opens the same step).
class CloseAppOnBack extends StatelessWidget {
  final Widget child;
  const CloseAppOnBack({super.key, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) SystemNavigator.pop();
    },
    child: child,
  );
}

/// Go to a screen and forget the ones before it.
void goTo(BuildContext context, Widget screen) =>
    Navigator.of(context).pushAndRemoveUntil(fadeRoute<void>(screen), (_) => false);

/// "—— OR ——" between the email button and Google.
class OrLine extends StatelessWidget {
  const OrLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: 16),
    child: Row(
      children: [
        Expanded(child: Divider(color: line, thickness: 1.2)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            tr('OR', 'أو'),
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: grey),
          ),
        ),
        Expanded(child: Divider(color: line, thickness: 1.2)),
      ],
    ),
  );
}

/// The child's hero in a circle, or a "?" bubble while the child has not picked one yet.
class HeroAvatar extends StatelessWidget {
  final String? character;
  final double radius;
  const HeroAvatar(this.character, {this.radius = 30, super.key});

  @override
  Widget build(BuildContext context) {
    final c = character;
    if (c == null) return HeroShuffle(radius: radius); // "who will it be?" until the child picks
    return HeroFace(c, size: radius * 2); // the whole portrait: bows and hands are not cut
  }
}

/// The hero as a big picture (Child Mode, the child's phone), or the shuffling heroes before the pick.
Widget heroPicture(String? character, double size, {String? mood}) =>
    character == null ? HeroAvatar(null, radius: size / 2) : HeroFace(character, size: size, mood: mood);

/// The child's hero: one clean round portrait per hero (its own ring and its own colour behind it).
/// The pictures look to the right, toward the text after them; in Arabic the text is on the left,
/// so the hero is mirrored. [glow] adds a soft shadow in the hero's colour.
class HeroFace extends StatelessWidget {
  final String? character;
  final double size;
  final Color? glow;

  /// A small mood touch on the picture: 'sleep' (moon + floating Z z), 'star' (time's up, well done),
  /// 'break' (a palette: go do something fun), 'pause' (the parent paused the phone), 'hi' (a wave),
  /// 'protect' (a shield). Null: just the hero.
  final String? mood;
  const HeroFace(this.character, {super.key, required this.size, this.glow, this.mood});

  /// The pose pictures that are in the app (`assets/characters/poses/HERO_POSE.webp`), read once at start.
  static Set<String> poses = {};
  static Future<void> loadPoses() async {
    try {
      final all = (await AssetManifest.loadFromAssetBundle(rootBundle)).listAssets();
      poses = {
        for (final a in all)
          if (a.startsWith('assets/characters/poses/') && a.endsWith('.webp')) a,
      };
    } catch (_) {
      // no manifest (tests): portraits only
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = mood;
    final pose = 'assets/characters/poses/${character}_$m.webp';
    // a real picture of the hero in this pose (sleeping, drawing…) wins over the badge
    if (m != null && character != null && poses.contains(pose)) return _picture(context, pose);
    final face = _face(context);
    if (m == null || character == null) return face;
    final badge = size * 0.30;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          face,
          if (m == 'sleep')
            Positioned(
              right: -size * 0.02,
              top: -size * 0.10,
              child: _Zzz(size: size * 0.34),
            ),
          PositionedDirectional(
            end: -badge * 0.05,
            bottom: size * 0.02,
            child: _MoodBadge(
              switch (m) {
                'sleep' => '🌙',
                'star' => '⭐',
                'break' => '🎨',
                'pause' => '⏸️',
                _ => '👋',
              },
              size: badge,
              wave: m == 'hi',
            ),
          ),
        ],
      ),
    );
  }

  Widget _face(BuildContext context) {
    final c = character;
    if (c == null) return HeroShuffle(radius: size / 2);
    return _picture(context, 'assets/characters/$c.png');
  }

  Widget _picture(BuildContext context, String asset) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget picture = Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      cacheWidth: (size * 2.5).round().clamp(64, 480),
      gaplessPlayback: true,
    );
    if (rtl) picture = Transform.flip(flipX: true, child: picture);
    if (glow == null) return picture;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: glow!.withValues(alpha: 0.25), blurRadius: size * 0.14, offset: Offset(0, size * 0.05)),
        ],
      ),
      child: picture,
    );
  }
}

/// The white round badge on the hero with one emoji; the wave rocks a few times, then rests.
class _MoodBadge extends StatefulWidget {
  final String emoji;
  final double size;
  final bool wave;
  const _MoodBadge(this.emoji, {required this.size, this.wave = false});

  @override
  State<_MoodBadge> createState() => _MoodBadgeState();
}

class _MoodBadgeState extends State<_MoodBadge> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    c.forward(); // pop in
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.size;
    return AnimatedBuilder(
      animation: c,
      builder: (_, child) {
        final v = c.value;
        final pop = Curves.elasticOut.transform((v * 1.6).clamp(0.0, 1.0));
        final rock = widget.wave ? math.sin(v * math.pi * 6) * 0.35 * (1 - v) : 0.0;
        return Transform.scale(
          scale: pop,
          child: Transform.rotate(angle: rock, child: child),
        );
      },
      child: Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFE8EDF4), width: d * 0.04),
          boxShadow: [BoxShadow(color: const Color(0x260B1B3F), blurRadius: d * 0.25, offset: Offset(0, d * 0.08))],
        ),
        child: Text(widget.emoji, style: TextStyle(fontSize: d * 0.52, height: 1.1)),
      ),
    );
  }
}

/// "z Z z" floating up from a sleeping hero: a few rounds, then it rests (the lock can stay up for hours).
class _Zzz extends StatefulWidget {
  final double size;
  const _Zzz({required this.size});

  @override
  State<_Zzz> createState() => _ZzzState();
}

class _ZzzState extends State<_Zzz> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  Timer? rest;

  @override
  void initState() {
    super.initState();
    c.repeat();
    rest = Timer(const Duration(seconds: 10), () {
      if (mounted) c.animateTo(0.55, duration: const Duration(milliseconds: 600)); // stop with the Z's showing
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
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: d,
          height: d,
          child: AnimatedBuilder(
            animation: c,
            builder: (_, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < 3; i++)
                  () {
                    final t = (c.value + i / 3) % 1.0;
                    return Positioned(
                      left: d * (0.05 + 0.32 * i) + math.sin(t * math.pi * 2) * d * 0.05,
                      bottom: d * 0.75 * t,
                      child: Opacity(
                        opacity: math.sin(t * math.pi).clamp(0.0, 1.0),
                        child: Text(
                          i == 1 ? 'Z' : 'z',
                          style: TextStyle(
                            fontSize: d * (0.30 + 0.10 * i),
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            shadows: const [Shadow(color: Color(0x660B1B3F), blurRadius: 6)],
                          ),
                        ),
                      ),
                    );
                  }(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Under a new password: three bars and a word. Red "Weak" · amber "Okay" · green "Strong", with one short tip.
/// Hidden while the field is empty. Listens to [controller] by itself.
class PasswordStrength extends StatelessWidget {
  final TextEditingController controller;
  const PasswordStrength(this.controller, {super.key});

  /// 0 empty · 1 weak · 2 okay · 3 strong. Below the app's rule (8+ characters, a letter and a number) is always weak.
  static int score(String p) {
    if (p.isEmpty) return 0;
    final letters = RegExp(r'[A-Za-z]').hasMatch(p), digits = RegExp(r'\d').hasMatch(p);
    if (p.length < 8 || !letters || !digits) return 1;
    var points = 0;
    if (p.length >= 12) points++;
    if (RegExp(r'[a-z]').hasMatch(p) && RegExp(r'[A-Z]').hasMatch(p)) points++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) points++;
    return points >= 2 ? 3 : 2;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, v, _) {
      final s = score(v.text);
      const colors = [Color(0xFFE9EEF5), Color(0xFFE5484D), Color(0xFFF5A524), Color(0xFF1F9D63)];
      final (word, tip) = switch (s) {
        1 => (
          tr('Weak', 'ضعيفة'),
          tr('Use 8+ characters with letters and numbers.', 'استخدم 8 حروف أو أكتر فيها حروف وأرقام.'),
        ),
        2 => (
          tr('Okay', 'معقولة'),
          tr(
            'Add a capital letter or a symbol (like ! or #) to make it strong.',
            'ضيف حرف كابيتال أو رمز (زي ! أو #) عشان تبقى قوية.',
          ),
        ),
        _ => (tr('Strong', 'قوية'), tr('Great password!', 'كلمة سر ممتازة!')),
      };
      return AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: s == 0
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (var i = 1; i <= 3; i++) ...[
                          if (i > 1) const SizedBox(width: 6),
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              height: 6,
                              decoration: BoxDecoration(
                                color: i <= s ? colors[s] : colors[0],
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 54,
                          child: Text(
                            word,
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: colors[s]),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(tip, style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7A90))),
                  ],
                ),
              ),
      );
    },
  );
}

/// A new notification while the app is open: a card slides down from the top (over every screen), like the
/// phone's own pop-up. Tap → [onTap]; swipe up or wait 5 s → it goes away.
void showTopNotice(
  BuildContext context, {
  required String emoji,
  required String title,
  required String text,
  bool alert = false,
  VoidCallback? onTap,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  _topNotice?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TopNotice(
      emoji: emoji,
      title: title,
      text: text,
      alert: alert,
      onTap: onTap,
      onGone: () {
        if (entry.mounted) entry.remove();
        if (_topNotice == entry) _topNotice = null;
      },
    ),
  );
  _topNotice = entry;
  overlay.insert(entry);
}

OverlayEntry? _topNotice;

/// Where the top card may start: below the camera (FullScreen.start reads the phone's own number).
double cameraLine = 28;

class _TopNotice extends StatefulWidget {
  final String emoji, title, text;
  final bool alert;
  final VoidCallback? onTap, onGone;
  const _TopNotice({
    required this.emoji,
    required this.title,
    required this.text,
    required this.alert,
    this.onTap,
    this.onGone,
  });

  @override
  State<_TopNotice> createState() => _TopNoticeState();
}

class _TopNoticeState extends State<_TopNotice> with SingleTickerProviderStateMixin {
  late final anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 280))..forward();
  Timer? auto;

  @override
  void initState() {
    super.initState();
    auto = Timer(const Duration(seconds: 5), _hide);
  }

  Future<void> _hide() async {
    auto?.cancel();
    if (!mounted) return;
    await anim.reverse();
    widget.onGone?.call();
  }

  @override
  void dispose() {
    auto?.cancel();
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.alert ? red : blue;
    final mq = MediaQuery.of(context);
    final top = math.max(cameraLine, math.max(mq.padding.top, mq.viewPadding.top));
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        top: false,
        bottom: false,
        minimum: EdgeInsets.fromLTRB(12, top + 6, 12, 0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480), // a centred card on tablets and sideways
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, -1.9), // fully above the screen
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
              child: GestureDetector(
                onTap: () {
                  _hide();
                  widget.onTap?.call();
                },
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) < 0) _hide();
                },
                child: Material(
                  color: Colors.white,
                  elevation: 10,
                  shadowColor: const Color(0x330B1B3F),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: color.withValues(alpha: 0.3), width: 1.2),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                          child: Text(widget.emoji, style: const TextStyle(fontSize: 20)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: navy),
                              ),
                              if (widget.text.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  widget.text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13, color: grey, height: 1.3),
                                ),
                              ],
                            ],
                          ),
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
}
