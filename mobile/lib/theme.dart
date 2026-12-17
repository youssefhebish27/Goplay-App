import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

const navy = Color(0xFF0B1B3F);
const blue = Color(0xFF1E88E5);
const grey = Color(0xFF7A8699);
const red = Color(0xFFD64545);
const cream = Color(0xFFFBF8F3);
const line = Color(0xFFE3E7ED);
const purple = Color(0xFF5B45D9);
const purpleLight = Color(0xFF7A63EE);
const green = Color(0xFF1F9D63);
const greenBg = Color(0xFFE2F6EC);
const amberBg = Color(0xFFFFF1CC);
const amberText = Color(0xFF8A5A00);

// Nunito has no Arabic letters: every Arabic letter is drawn with Baloo Bhaijaan 2 (rounded, like Nunito),
// so English words inside Arabic text (GoPlay, PIN) stay in Nunito.
const arabicFont = 'BalooBhaijaan2';
final theme = ThemeData(
  fontFamily: 'Nunito',
  fontFamilyFallback: const [arabicFont],
  colorSchemeSeed: blue,
  scaffoldBackgroundColor: cream,
  // A light page change (fade + small slide): the default Android zoom is heavy on older tablets.
  pageTransitionsTheme: const PageTransitionsTheme(
    builders: {TargetPlatform.android: FadeUpwardsPageTransitionsBuilder()},
  ),
);

/// Responsive: the screens are drawn for a phone. A tablet (shortest side 600+) gets the same screens
/// only a little bigger (×1.1), so text stays a normal size; the extra room is used by [PhoneWidth]
/// (a centred column) and, when the tablet is sideways, by two-column layouts ([isWide]).
class FitScreen extends StatelessWidget {
  final Widget child;
  const FitScreen({super.key, required this.child});

  static double scaleFor(Size s) => s.shortestSide >= 600 ? 1.1 : 1.0;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final k = scaleFor(mq.size);
    if (k == 1) return child;
    final small = mq.size / k; // the space the screens are laid out in
    return Transform.scale(
      scale: k,
      alignment: Alignment.topLeft,
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: small.width,
        maxWidth: small.width,
        minHeight: small.height,
        maxHeight: small.height,
        child: MediaQuery(
          data: mq.copyWith(
            size: small,
            devicePixelRatio: mq.devicePixelRatio * k, // pictures load sharp enough for the bigger size
            padding: mq.padding / k,
            viewPadding: mq.viewPadding / k,
            viewInsets: mq.viewInsets / k, // the keyboard
          ),
          child: child,
        ),
      ),
    );
  }
}

/// A tablet turned sideways: wide and not tall, so some screens show two columns.
bool isWide(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width > s.height && s.width >= 900;
}

/// Keeps content from getting too wide (a centred column on tablets). [maxWidth] is bigger for two-column screens.
class PhoneWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const PhoneWidth({super.key, required this.child, this.maxWidth = 560});

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1, // as tall as its child: full screens stay full, sheets stay short
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
}

/// A screen column that fills the height (so Spacers spread it like the design), and scrolls
/// instead of overflowing when the screen is short (a tablet sideways, or the keyboard is up).
class FillScroll extends StatelessWidget {
  final EdgeInsets padding;
  final Widget child;
  const FillScroll({super.key, this.padding = EdgeInsets.zero, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: padding,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: (box.maxHeight - padding.vertical).clamp(0, double.infinity)),
        child: IntrinsicHeight(child: child),
      ),
    ),
  );
}

/// The white rounded "<" button at the top of a screen.
class BackSquareButton extends StatelessWidget {
  final VoidCallback? onTap;
  const BackSquareButton({super.key, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 1,
    shadowColor: const Color(0x22000000),
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      // "<" in English, ">" in Arabic: Flutter turns chevron icons around by itself in right-to-left
      child: const SizedBox(width: 48, height: 48, child: Icon(Icons.chevron_left, color: navy, size: 28)),
    ),
  );
}

/// The big bottom button. [outlined] = the white one (Get a new code / Unlock now).
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final bool outlined;
  final IconData? icon;
  const BigButton(this.label, {super.key, this.onTap, this.busy = false, this.outlined = false, this.icon});

  @override
  Widget build(BuildContext context) {
    final text = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 22), const SizedBox(width: 8)],
        Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      ],
    );
    if (outlined) {
      return SizedBox(
        width: double.infinity,
        height: 58,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: navy,
            side: const BorderSide(color: line, width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          onPressed: busy ? null : onTap,
          child: busy ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)) : text,
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: blue,
          disabledBackgroundColor: busy ? blue : const Color(0xFFE6E9EE),
          disabledForegroundColor: const Color(0xFF9AA5B4),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        onPressed: busy ? null : onTap,
        child: busy
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
              )
            : text,
      ),
    );
  }
}

/// The page title row: white "<" on the left, title in the middle.
class TopBar extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final Widget? end; // e.g. the ✕ that leaves "Add a child"
  const TopBar(this.title, {super.key, this.onBack, this.end});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
    child: SizedBox(
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: BackSquareButton(onTap: onBack ?? () => Navigator.of(context).maybePop()),
          ),
          Text(
            title,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy),
          ),
          if (end != null) Align(alignment: AlignmentDirectional.centerEnd, child: end),
        ],
      ),
    ),
  );
}

/// Small rounded label (Expires in 04:42 / ✓ Connected / ✓ Adam's phone got it).
class Chip2 extends StatelessWidget {
  final String text;
  final Color color, background;
  final IconData? icon;
  final bool small;
  const Chip2(this.text, {super.key, required this.color, required this.background, this.icon, this.small = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: small ? 8 : 11, vertical: small ? 4 : 5),
    decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 15, color: color), const SizedBox(width: 5)],
        Text(
          text,
          style: TextStyle(fontSize: small ? 12 : 13, fontWeight: FontWeight.w800, color: color),
        ),
      ],
    ),
  );
}

/// A short message: a white card with a green ✓ (a red ! when [error], a blue i when [info]) and the text.
/// [above] = space under it: 152 keeps it above the big buttons at the bottom of most screens;
/// screens with a bottom bar (Home) pass a small number so it sits just above the bar.
void toast(BuildContext context, String text, {bool error = false, bool info = false, double above = 152}) {
  final side = math.max(16.0, (MediaQuery.sizeOf(context).width - 440) / 2);
  final color = error ? red : (info ? blue : green);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(side, 0, side, above),
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        backgroundColor: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: color.withValues(alpha: 0.25), width: 1.2),
        ),
        duration: Duration(milliseconds: error || info ? 3200 : 2200),
        content: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(
                error ? Icons.priority_high_rounded : (info ? Icons.info_outline_rounded : Icons.check_rounded),
                color: color,
                size: 19,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy, height: 1.3),
              ),
            ),
          ],
        ),
      ),
    );
}
