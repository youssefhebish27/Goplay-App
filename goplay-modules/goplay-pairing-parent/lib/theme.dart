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

final theme = ThemeData(fontFamily: 'Nunito', colorSchemeSeed: blue, scaffoldBackgroundColor: cream);

/// Responsive: the screens are drawn for a phone (about 420 × 860) and grown evenly to fill
/// bigger screens like the tablet, so text, pictures and gaps all keep the design's proportions.
/// Phones are left as they are (scale 1).
class FitScreen extends StatelessWidget {
  final Widget child;
  const FitScreen({super.key, required this.child});

  static const designWidth = 420.0, designHeight = 860.0;

  static double scaleFor(Size s) =>
      [s.width / designWidth, s.height / designHeight].reduce((a, b) => a < b ? a : b).clamp(1.0, 3.0);

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final k = scaleFor(mq.size);
    if (k <= 1.02) return child;
    final small = mq.size / k; // the phone-sized space the screens are laid out in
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

/// Keeps content from getting too wide (e.g. a tablet turned sideways).
class PhoneWidth extends StatelessWidget {
  final Widget child;
  const PhoneWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Center(
    heightFactor: 1, // as tall as its child: full screens stay full, sheets stay short
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: child),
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
            ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
            : text,
      ),
    );
  }
}

/// The page title row: white "<" on the left, title in the middle.
class TopBar extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  const TopBar(this.title, {super.key, this.onBack});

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

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));
