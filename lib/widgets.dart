// Small pieces used by several screens.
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
class PinDots extends StatelessWidget {
  final int filled;
  final bool wrong;
  const PinDots(this.filled, {super.key, this.wrong = false});

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 4; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 9),
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? (wrong ? red : navy) : Colors.transparent,
              border: Border.all(color: wrong ? red : navy, width: 2.5),
            ),
          ),
      ],
    ),
  );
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
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 16),
    child: Row(
      children: [
        Expanded(child: Divider(color: line, thickness: 1.2)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'OR',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: grey),
          ),
        ),
        Expanded(child: Divider(color: line, thickness: 1.2)),
      ],
    ),
  );
}

/// "G  Continue with Google" (P-01, P-02). Test build: the button is there, Google sign-in comes later.
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 56,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: navy,
        side: const BorderSide(color: line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: () => toast(context, 'Google sign-in is coming soon. Use your email for now.'),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => const SweepGradient(
              colors: [Color(0xFF4285F4), Color(0xFF34A853), Color(0xFFFBBC05), Color(0xFFEA4335), Color(0xFF4285F4)],
            ).createShader(r),
            child: const Text('G', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 10),
          const Text('Continue with Google', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ],
      ),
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
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFEAF3FC),
      backgroundImage: ResizeImage(AssetImage('assets/characters/$c.png'), width: (radius * 6).round()),
    );
  }
}

/// The hero as a big picture (Child Mode, the child's phone), or the shuffling heroes before the pick.
Widget heroPicture(String? character, double size) => character == null
    ? HeroAvatar(null, radius: size / 2)
    : Image.asset('assets/characters/$character.png', width: size, height: size, cacheWidth: (size * 3).round());

/// The hero in a soft round frame, with a mood picture ('talk', 'happy', 'surprised', 'sad').
/// The mood pictures end flat at the bottom; the circle hides that edge, so nothing looks cut.
/// The 'talk' pictures look and point to their left side of the picture (our right): put the
/// text on the right in English. [faceStart] mirrors the hero so it faces the text in Arabic too.
class HeroFace extends StatelessWidget {
  final String? character;
  final String mood;
  final double size;
  final Color? ring;
  final bool faceStart;
  const HeroFace(
    this.character, {
    super.key,
    this.mood = 'talk',
    required this.size,
    this.ring,
    this.faceStart = false,
  });

  static const colors = {
    'k1_boy_yellow': Color(0xFFFFC83D),
    'k2_boy_green': Color(0xFF3CC98B),
    'k3_boy_red': Color(0xFFFF6B5E),
    'k4_girl_pink': Color(0xFFFF8CC6),
    'k5_girl_yellow': Color(0xFFFFB627),
    'k6_girl_purple': Color(0xFF9B7BFF),
  };

  @override
  Widget build(BuildContext context) {
    final c = character;
    if (c == null) return HeroShuffle(radius: size / 2);
    final tint = colors[c] ?? blue;
    // English: text after the hero (on the right) → no flip. Arabic: text on the left → flip.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final flip = rtl != faceStart;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: ring ?? tint.withValues(alpha: 0.55), width: (size * 0.03).clamp(2.0, 6.0)),
        boxShadow: [
          BoxShadow(color: tint.withValues(alpha: 0.22), blurRadius: size * 0.14, offset: Offset(0, size * 0.04)),
        ],
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(colors: [tint.withValues(alpha: 0.32), tint.withValues(alpha: 0.04)]),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Transform.flip(
                flipX: flip,
                child: Image.asset(
                  'assets/characters/${c}_$mood.webp',
                  width: size,
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.bottomCenter,
                  cacheWidth: (size * 2.5).round(),
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => Image.asset('assets/characters/$c.png', width: size, height: size),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
