import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'theme.dart';

/// "<" (or Android Back) after pairing, like the child app's "<": disconnect Adam's phone and go back
/// to Welcome, so "I'm a Parent" makes a new QR. Test module only — the real app unpairs from P-30.
Future<void> resetToWelcome(BuildContext context) async {
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())),
  );
  try {
    await Api.reset();
    nav.popUntil((r) => r.isFirst);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text("${Api.child?.name ?? 'Adam'}'s phone was disconnected. Tap I'm a Parent for a new QR.")),
      );
  } on ApiError catch (e) {
    nav.pop(); // the spinner
    if (context.mounted) toast(context, e.friendly);
  }
}

/// Android Back does the same as "<".
class ResetOnBack extends StatelessWidget {
  final Widget child;
  const ResetOnBack({super.key, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) resetToWelcome(context);
    },
    child: child,
  );
}
