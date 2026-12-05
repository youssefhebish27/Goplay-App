// GoPlay lock module — test app.
// Two screens from the design: C-02 "Protect this phone" (with Lock now instead of Finish setup)
// and the lock screen C-06b, which Kotlin shows on top of every app.
import 'package:material_ui/material_ui.dart';

import 'lock_screen.dart';
import 'protect_screen.dart';

final theme = ThemeData(fontFamily: 'Nunito', colorSchemeSeed: const Color(0xFF1E88E5));

const appName = 'GoPlay_Lock_Module';

void main() => runApp(MaterialApp(title: appName, debugShowCheckedModeBanner: false, theme: theme, home: const ProtectScreen()));

/// The lock screen's own little app. Kotlin runs it in a second Flutter engine
/// and draws it in the window that sits on top of every app.
@pragma('vm:entry-point')
void lockMain() => runApp(MaterialApp(title: appName, debugShowCheckedModeBanner: false, theme: theme, home: const LockScreen()));
