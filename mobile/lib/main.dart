// GoPlay — the parent's first journey + the child phone, against the real goplay-backend:
// Parent: S-01 Splash → S-02 Language → S-03..05 Onboarding → S-06 Welcome → P-02 Create account → P-02s
//   → P-06 / P-06c / P-06s Parent PIN → P-07 Add your child → P-08 Screen rules → P-09 Reward Shop
//   → P-11 Connect → P-11b → P-13 Home.
//   P-11 → This phone (P-12) → C-04c Child Mode → C-20 Parent PIN → P-13.
// Log in: S-06 → P-01 Log In → where the parent stopped. Forgot password: P-03 → P-04 → email → P-05 → P-05s.
// Child:  S-06 Welcome → C-01 Connect (scan the QR) → C-01s Hi Ali! → C-02 Protect this phone → C-02s All set.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:goplay_lock/goplay_lock.dart';
import 'package:material_ui/material_ui.dart';

import 'lang.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screens.dart';
import 'screens/splash_screen.dart';
import 'api.dart';
import 'server.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// Lets an app link (the reset email button) open a screen while the app is already open.
final navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FullScreen.start();
  Api.watchResume();
  HeroFace.loadPoses();
  Server.load = () => Store.get('server');
  Server.save = (u) => Store.set('server', u);
  // The reset email button while GoPlay is open → P-05 Create a new password
  AppLink.listen((link) {
    final token = AppLink.resetToken(link);
    if (token != null) {
      navigatorKey.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => NewPasswordScreen(token: token)),
        (_) => false,
      );
    }
  });
  runApp(
    ValueListenableBuilder<String>(
      valueListenable: Lang.notifier,
      builder: (_, lang, _) => MaterialApp(
        title: 'GoPlay',
        navigatorKey: navigatorKey,
        debugShowCheckedModeBanner: false,
        theme: theme,
        // Arabic = the whole app right-to-left
        builder: (context, child) => Directionality(
          textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: FullScreen(child: FitScreen(child: child!)),
        ),
        home: ServerGate(
          // A child phone: the laptop's address may have changed, so the lock module gets the new one.
          onReady: () async {
            final link = await ChildLink.load();
            if (link != null) await GoplayLock.start(deviceToken: link.deviceToken, apiUrl: apiUrl);
          },
          child: const SplashScreen(),
        ),
      ),
    ),
  );
}

/// The lock screen the lock module draws over every app on the child's phone (its second Flutter engine starts here).
@pragma('vm:entry-point')
Future<void> lockMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  HeroFace.loadPoses();
  // This engine can't read the app's saved values: the lock module keeps a copy of the language.
  try {
    Lang.notifier.value = await GoplayLock.language();
  } catch (_) {}
  runApp(
    ValueListenableBuilder<String>(
      valueListenable: Lang.notifier, // the lock screen updates it when the app's language changed
      builder: (_, lang, _) => MaterialApp(
        title: 'GoPlay',
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) =>
            Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: child!),
        home: const LockScreen(),
      ),
    ),
  );
}

/// Full screen: no status bar (time, Wi-Fi, battery) over the app. Android shows the bars again when the
/// keyboard opens or after a swipe from the edge, so they are hidden again a moment later.
class FullScreen extends StatefulWidget {
  final Widget child;
  const FullScreen({super.key, required this.child});

  /// The status bar's height, with the camera inside it. Some phones (Xiaomi) say "nothing to avoid" when the bar
  /// is hidden, so a card at the top landed on the camera: cards start below this line.
  static void start() {
    hide();
    const MethodChannel('goplay_test/device')
        .invokeMethod<double>('statusBar')
        .then((v) => cameraLine = v ?? cameraLine, onError: (_) {});
    SystemChrome.setSystemUIChangeCallback((visible) async {
      if (visible) Future.delayed(const Duration(seconds: 2), hide);
    });
  }

  static void hide() => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  @override
  State<FullScreen> createState() => _FullScreenState();
}

class _FullScreenState extends State<FullScreen> with WidgetsBindingObserver {
  Timer? later;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    later?.cancel();
    super.dispose();
  }

  void _hideSoon() {
    later?.cancel();
    later = Timer(const Duration(milliseconds: 700), () {
      final view = WidgetsBinding.instance.platformDispatcher.views.first;
      if (view.viewInsets.bottom == 0) FullScreen.hide(); // the keyboard is closed
    });
  }

  @override
  void didChangeMetrics() => _hideSoon(); // keyboard opened / closed, or the screen turned

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _hideSoon();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
