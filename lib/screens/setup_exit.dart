// The way out of "Add a child" when it was opened with + on Home (Setup.draft.fromHome):
// the ✕ goes back to Home (after asking), and the phone's Back button goes one step back.
// The first child (right after making the account) keeps the old rule: Back closes the app,
// because there is no Home to go back to yet.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_screen.dart';

/// Android Back on a setup step: one step back ([onBack]) when started from Home, else close the app.
class SetupBack extends StatelessWidget {
  final VoidCallback onBack;
  final Widget child;
  const SetupBack({super.key, required this.onBack, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      Setup.draft.fromHome ? onBack() : SystemNavigator.pop();
    },
    child: child,
  );
}

/// "Stop adding Lina?" → Home. Nothing to ask when the child is already saved and only the
/// phone is left: they connect it later with Connect on Home.
Future<void> leaveSetup(BuildContext context) async {
  final d = Setup.draft;
  final name = d.name.trim().isEmpty ? tr('this child', 'الطفل ده') : d.name.trim();
  if (d.childId == null) {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          tr('Stop adding $name?', 'توقف إضافة $name؟'),
          style: const TextStyle(fontWeight: FontWeight.w900, color: navy),
        ),
        content: Text(
          tr("What you filled in won't be saved.", 'اللي كتبته مش هيتحفظ.'),
          style: const TextStyle(fontSize: 15, color: grey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(tr('Keep going', 'كمّل'), style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              tr('Leave', 'اخرج'),
              style: const TextStyle(fontWeight: FontWeight.w800, color: red),
            ),
          ),
        ],
      ),
    );
    if (leave != true) return;
  }
  Setup.draft = ChildDraft();
  if (context.mounted) goTo(context, const HomeScreen());
}

/// The ✕ in the top corner of a setup step.
class CloseSquareButton extends StatelessWidget {
  final VoidCallback onTap;
  const CloseSquareButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 1,
    shadowColor: const Color(0x22000000),
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: const SizedBox(width: 48, height: 48, child: Icon(Icons.close_rounded, color: navy, size: 26)),
    ),
  );
}
