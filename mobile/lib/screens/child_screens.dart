// Child phone: C-01 Connect to your parent → C-01s "Hi Ali!".
// Copied from the child pairing module (goplay-pairing, not changed) and made to fit this app:
// it calls the real server (POST /child/connect), with no lock / protection part.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'hero_screen.dart';
import '../api.dart';
import '../guard.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'protect_screen.dart';
import 'start_screens.dart';
import '../lang.dart';

/// The code inside the parent's QR: "goplay://pair?code=482910" (or just "482910").
String? codeFromQr(String raw) {
  final s = raw.trim();
  final six = RegExp(r'^\d{6}$');
  if (six.hasMatch(s)) return s;
  final uri = Uri.tryParse(s);
  if (uri == null || uri.scheme != 'goplay' || uri.host != 'pair') return null;
  final code = uri.queryParameters['code'];
  return code != null && six.hasMatch(code) ? code : null;
}

/// What the child reads under the boxes (C-01x).
String _childMessage(ApiError e) => switch (e.code) {
  'CODE_INVALID' => tr(
    "This code doesn't work. Check it on your parent's phone.",
    'الكود ده مش شغال. راجعه على تليفون بابا أو ماما.',
  ),
  'CODE_EXPIRED' => tr('This code expired. Ask for a new one.', 'الكود ده خلص وقته. اطلب واحد جديد.'),
  'DEVICE_ALREADY_PAIRED' => tr(
    'You already have a phone connected. Ask your parent to unpair it first.',
    'عندك تليفون متوصل بالفعل. اطلب من بابا أو ماما يفصلوه الأول.',
  ),
  'TOO_MANY_REQUESTS' => tr('Too many tries. Wait 15 minutes.', 'محاولات كتير. استنى 15 دقيقة.'),
  'NETWORK' => tr('No internet. Check the Wi-Fi and try again.', 'مفيش نت. اتأكد من الواي فاي وجرّب تاني.'),
  'VALIDATION_ERROR' => tr(
    'Type the 6 digits from your parent\'s phone.',
    'اكتب الـ 6 أرقام اللي على تليفون بابا أو ماما.',
  ),
  _ => tr('Something went wrong. Try again.', 'حصلت مشكلة. جرّب تاني.'),
};

/// C-01 "Connect to your parent": scan the parent's QR, or type the 6 digits. Errors show on the same screen.
class ChildConnectScreen extends StatefulWidget {
  const ChildConnectScreen({super.key});

  @override
  State<ChildConnectScreen> createState() => _ChildConnectScreenState();
}

class _ChildConnectScreenState extends State<ChildConnectScreen> with WidgetsBindingObserver {
  // Small camera picture (640×480) + QR only: light work for older phones.
  final camera = MobileScannerController(formats: const [BarcodeFormat.qrCode], cameraResolution: const Size(640, 480));
  final codeCtl = TextEditingController();
  final focus = FocusNode();

  String? error;
  bool badCode = false; // red boxes (the code itself is wrong), not for network errors
  String? qrNote; // the camera saw a QR that isn't a GoPlay code
  String? lastQr; // a scanned code that failed: don't try it again on every camera frame
  bool busy = false, done = false;

  String get code => codeCtl.text;

  int retries = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Api.warmUp(); // the connection is ready before the QR is seen
    codeCtl.addListener(Api.warmUp);
    focus.addListener(() => setState(() {}));
    // The camera can fail to start when this screen opens by itself (the parent removed this phone while
    // GoPlay was in the background, or the phone was still busy): try again by itself, twice.
    camera.addListener(() {
      final e = camera.value.error;
      if (e == null || done || retries >= 2 || e.errorCode == MobileScannerErrorCode.permissionDenied) return;
      retries++;
      Future<void>.delayed(const Duration(milliseconds: 1200), _restartCamera);
    });
  }

  Future<void> _restartCamera() async {
    if (!mounted || done) return;
    try {
      await camera.stop();
      await camera.start();
    } catch (_) {
      // still not working: the message stays, with "Try again" and typing the code
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    codeCtl.dispose();
    focus.dispose();
    camera.dispose();
    super.dispose();
  }

  /// Back from Android Settings after "allow camera": try the camera again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && camera.value.error != null && !done) {
      retries = 0;
      unawaited(_restartCamera());
    }
  }

  void _onDetect(BarcodeCapture cap) {
    if (busy || done) return;
    for (final b in cap.barcodes) {
      final c = b.rawValue == null ? null : codeFromQr(b.rawValue!);
      if (c == null) continue;
      if (c == lastQr) return; // this one already failed
      lastQr = c;
      codeCtl.text = c;
      _connect(); // a QR connects at once
      return;
    }
    if (qrNote == null) {
      setState(
        () => qrNote = tr(
          "This QR isn't a GoPlay code. Scan the one on your parent's phone.",
          'الـ QR ده مش كود GoPlay. صوّر اللي على تليفون بابا أو ماما.',
        ),
      );
    }
  }

  Future<void> _connect() async {
    if (code.length != 6 || busy) return;
    focus.unfocus();
    setState(() {
      busy = true;
      error = null;
      qrNote = null;
    });
    try {
      final link = await Api.childConnect(code);
      done = true;
      unawaited(camera.stop().catchError((_) {}));
      if (mounted) goTo(context, heroFirst(link, ChildHiScreen.new)); // connected: no way back to this screen
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        error = _childMessage(e);
        badCode = e.code != 'NETWORK' && e.code != 'SERVER_ERROR';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Back: to the screen before, or to "I'm a Parent / I'm a Child" when this screen was opened on its own
  /// (the parent disconnected this phone), so the phone is never stuck here.
  void _back() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      goTo(context, const WelcomeScreen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final canConnect = code.length == 6;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) _back(); // Android Back works like the screen's Back
      },
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: BackSquareButton(onTap: busy ? null : _back),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: Column(
                      children: [
                        Text(
                          tr('Connect to your parent', 'اتوصل بأهلك'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: navy),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr(
                            'Ask Mum or Dad to open GoPlay and show you the code.',
                            'اطلب من ماما أو بابا يفتحوا GoPlay ويوروك الكود.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15, color: grey, height: 1.35),
                        ),
                        const SizedBox(height: 18),
                        _camera(),
                        if (qrNote != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            qrNote!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13, color: red, fontWeight: FontWeight.w700),
                          ),
                        ],
                        const SizedBox(height: 20),
                        const _OrDivider(),
                        const SizedBox(height: 16),
                        _boxes(),
                        if (error != null) ...[const SizedBox(height: 6), ErrorLine(error!)],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: BigButton(tr('Connect', 'اتوصل'), busy: busy, onTap: canConnect ? _connect : null),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A square camera box, like the QR it looks for.
  Widget _camera() => LayoutBuilder(
    builder: (_, c) => Center(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox.square(
          dimension: c.maxWidth < 300 ? c.maxWidth : 300,
          child: MobileScanner(
            controller: camera,
            onDetect: _onDetect,
            placeholderBuilder: (_) => const ColoredBox(color: Color(0xFF26324D)),
            errorBuilder: (_, e) => _cameraOff(e),
            overlayBuilder: (_, _) => const _ScanOverlay(),
          ),
        ),
      ),
    ),
  );

  /// C-01x: the child said no to the camera (or there is no camera). Typing still works.
  Widget _cameraOff(MobileScannerException e) {
    final denied = e.errorCode == MobileScannerErrorCode.permissionDenied;
    return Container(
      color: const Color(0xFFF0F3F7),
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('📷', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 10),
          Text(
            denied ? tr('The camera is off', 'الكاميرا مقفولة') : tr("The camera isn't working", 'الكاميرا مش شغالة'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy),
          ),
          const SizedBox(height: 6),
          if (denied)
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                Text(
                  tr('Type the code instead, or ', 'اكتب الكود بدالها، أو '),
                  style: TextStyle(fontSize: 15, color: grey),
                ),
                GestureDetector(
                  onTap: PhoneInfo.openAppSettings,
                  child: Text(
                    tr('allow camera', 'اسمح بالكاميرا'),
                    style: TextStyle(fontSize: 15, color: blue, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              children: [
                Text(
                  tr('Type the code instead, or ', 'اكتب الكود بدالها، أو '),
                  style: TextStyle(fontSize: 15, color: grey),
                ),
                GestureDetector(
                  onTap: () {
                    retries = 0;
                    _restartCamera();
                  },
                  child: Text(
                    tr('try again', 'جرّب تاني'),
                    style: TextStyle(fontSize: 15, color: blue, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Six boxes. A hidden text field on top takes the typing (number keyboard).
  Widget _boxes() {
    final next = code.length.clamp(0, 5);
    return SizedBox(
      height: 68,
      child: Directionality(
        textDirection: TextDirection.ltr, // a code reads left to right in Arabic too
        child: Stack(
          children: [
            Row(
              children: [
                for (var i = 0; i < 6; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: _Box(
                        i < code.length ? code[i] : '',
                        active: focus.hasFocus && i == next,
                        bad: badCode && error != null,
                      ),
                    ),
                  ),
              ],
            ),
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: codeCtl,
                  focusNode: focus,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  onChanged: (v) => setState(() {
                    error = null; // editing a digit takes the red away
                    lastQr = null;
                    if (v.length == 6) focus.unfocus();
                  }),
                  onSubmitted: (_) => _connect(),
                  decoration: const InputDecoration(border: InputBorder.none, counterText: ''),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Box extends StatelessWidget {
  final String digit;
  final bool active, bad;
  const _Box(this.digit, {required this.active, required this.bad});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: bad ? const Color(0xFFFFF4F4) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: bad ? red : (active ? blue : line), width: bad || active ? 2 : 1.5),
    ),
    child: Text(
      digit,
      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
    ),
  );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Divider(color: line, thickness: 2)),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          tr('OR TYPE THE CODE', 'أو اكتب الكود'),
          style: TextStyle(fontSize: 13, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: Color(0xFF9AA5B4)),
        ),
      ),
      Expanded(child: Divider(color: line, thickness: 2)),
    ],
  );
}

/// White corners + "Point at the QR code" on top of the camera picture.
class _ScanOverlay extends StatelessWidget {
  const _ScanOverlay();

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned.fill(child: CustomPaint(painter: _Corners())),
      Align(
        alignment: Alignment.topCenter,
        child: Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(color: const Color(0x99404A60), borderRadius: BorderRadius.circular(12)),
          child: Text(
            tr('Point at the QR code', 'وجّه الكاميرا على الـ QR'),
            style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    ],
  );
}

class _Corners extends CustomPainter {
  const _Corners();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const inset = 18.0, len = 34.0, r = 14.0;
    void corner(double x, double y, double dx, double dy) {
      final path = Path()
        ..moveTo(x, y + dy * len)
        ..lineTo(x, y + dy * r)
        ..quadraticBezierTo(x, y, x + dx * r, y)
        ..lineTo(x + dx * len, y);
      canvas.drawPath(path, p);
    }

    corner(inset, inset, 1, 1);
    corner(s.width - inset, inset, -1, 1);
    corner(inset, s.height - inset, 1, -1);
    corner(s.width - inset, s.height - inset, -1, -1);
  }

  @override
  bool shouldRepaint(_Corners old) => false;
}

/// C-01s "Hi Ali! 👋" — this phone is connected to the parent → Continue → C-02 Protect this phone.
class ChildHiScreen extends StatelessWidget {
  final ChildLink link;
  const ChildHiScreen(this.link, {super.key});

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false, // Android Back does nothing: the phone is already connected
    child: Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: FillScroll(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              children: [
                const Spacer(flex: 2),
                heroPicture(link.character, 210, mood: 'hi'),
                const SizedBox(height: 26),
                Text(
                  tr('Hi ${link.childName}! 👋', 'أهلًا يا ${link.childName}! 👋'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: navy),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    "This phone is now connected to ${known(link.kidsCallMe)}'s GoPlay.",
                    'التليفون ده اتوصل بـ GoPlay بتاع ${known(link.kidsCallMe)}.',
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: grey),
                ),
                const SizedBox(height: 26),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF6FF),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFCFE3FA), width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Text('🛡️', style: TextStyle(fontSize: 26)),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          tr(
                            'Next, Mum or Dad sets up protection with you. It takes 2 minutes.',
                            'دلوقتي ماما أو بابا هيجهزوا الحماية معاك. هتاخد دقيقتين.',
                          ),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 3),
                BigButton(tr('Continue', 'كمّل'), onTap: () => goTo(context, ProtectScreen(link))),
                const SizedBox(height: 6),
                ResetButton(link: link),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Disconnect this phone (Parent PIN first), the same as the "<" on "Hi Adam" in the child pairing module:
/// stop the lock, forget the connection on this phone and go back to Welcome.
/// (In the real app only the parent can unpair.)
class ResetButton extends StatelessWidget {
  final ChildLink link;
  const ResetButton({super.key, required this.link});

  /// Only a parent can reset: the Parent PIN first (checked by the server), then Reset.
  Future<void> _reset(BuildContext context) async {
    final pin = TextEditingController();
    String? error;
    var busy = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            tr('Parent PIN', 'PIN الأهل'),
            style: TextStyle(fontWeight: FontWeight.w900, color: navy),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(
                  'Only a parent can reset this phone. The lock stops and the phone forgets the connection.',
                  'الأب أو الأم بس يقدروا يفصلوا التليفون ده. القفل هيقف والتليفون هينسى الربط.',
                ),
                style: TextStyle(fontSize: 14.5, color: grey, height: 1.35),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: pin,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, letterSpacing: 14, fontWeight: FontWeight.w900),
                decoration: InputDecoration(counterText: '', errorText: error, hintText: '••••'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel', 'إلغاء'))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: red),
              onPressed: busy
                  ? null
                  : () async {
                      if (pin.text.length != 4) return set(() => error = tr('Type the 4 digits', 'اكتب الـ 4 أرقام'));
                      set(() => busy = true);
                      try {
                        await Api.childDisconnect(link.deviceToken, pin.text); // the parent's app hears it now
                        if (c.mounted) Navigator.pop(c, true);
                      } on ApiError catch (e) {
                        set(() {
                          busy = false;
                          error = e.code == 'PIN_LOCKED'
                              ? tr('Too many tries. Wait a little.', 'محاولات كتير. استنى شوية.')
                              : (e.code == 'PIN_WRONG' ? tr('Wrong PIN', 'الـ PIN غلط') : e.friendly);
                        });
                      }
                    },
              child: Text(tr('Reset', 'افصل')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await Guard.stop();
    await ChildLink.clear();
    await Store.remove('childPhone'); // a full reset: the phone may become a parent's phone
    if (context.mounted) goTo(context, const WelcomeScreen());
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => _reset(context),
    icon: const Icon(Icons.restart_alt, color: grey, size: 20),
    label: Text(
      tr('Disconnect this phone', 'افصل التليفون ده'),
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: grey),
    ),
  );
}

/// The child's phone asks "Pick your hero" first if the child has not picked one yet.
Widget heroFirst(ChildLink link, Widget Function(ChildLink) then) => link.character != null
    ? then(link)
    : HeroPickScreen(
        childName: link.childName,
        save: (c) async {
          await Api.childPickHero(link.deviceToken, c);
          await link.withCharacter(c).save(); // the next launch remembers it
        },
        next: (c) => then(link.withCharacter(c)),
      );
