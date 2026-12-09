// GoPlay pairing module — parent test app.
// S-06 Welcome → P-11 Connect Adam (QR) → P-11b Adam's phone is connected! → P-15 Adam's screen time
// → P-16 Lock now → P-15b Locked by you → Unlock now.
import 'package:material_ui/material_ui.dart';

import 'server.dart';
import 'theme.dart';
import 'welcome_screen.dart';

void main() {
  runApp(
    MaterialApp(
      title: 'GoPlay_Pairing_Module_Parent',
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, child) => FitScreen(child: child!),
      home: const ServerGate(child: WelcomeScreen()),
    ),
  );
}
