import 'package:material_ui/material_ui.dart';

const navy = Color(0xFF0B1B3F);
const blue = Color(0xFF1E88E5);
const grey = Color(0xFF7A8699);
const red = Color(0xFFD64545);
const cream = Color(0xFFFBF8F3);
const line = Color(0xFFE3E7ED);

final theme = ThemeData(
  fontFamily: 'Nunito',
  colorSchemeSeed: blue,
  scaffoldBackgroundColor: cream,
);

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

/// The big bottom button (Connect).
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  const BigButton(this.label, {super.key, this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) => SizedBox(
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
              : Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        ),
      );
}
