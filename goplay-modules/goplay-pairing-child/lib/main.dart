// GoPlay pairing module — test app.
// Child side: S-06 Welcome → C-01 Connect to your parent → C-01s Hi Adam! (🛡️ → C-02 Protect this phone).
// With the real server the parent's phone can lock this one (lock module + PolicySync.kt).
import 'package:material_ui/material_ui.dart';

import 'hi_screen.dart';
import 'lock_screen.dart';
import 'pairing_api.dart';
import 'theme.dart';
import 'welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final saved = await Store.load(); // already connected → straight to "Hi Adam!"
  runApp(MaterialApp(
    title: 'GoPlay_Pairing_Module_Child',
    debugShowCheckedModeBanner: false,
    theme: theme,
    builder: (context, child) => FitScreen(child: child!), // tablets: the same design, bigger
    home: saved == null ? const WelcomeScreen() : HiScreen(saved),
  ));
}

/// The lock screen the lock module draws over every app (its second Flutter engine starts here).
@pragma('vm:entry-point')
void lockMain() => runApp(MaterialApp(
      title: 'GoPlay_Pairing_Module_Child',
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: const LockScreen(),
    ));
