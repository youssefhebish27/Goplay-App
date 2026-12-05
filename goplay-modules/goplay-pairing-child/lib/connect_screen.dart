import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'hi_screen.dart';
import 'pairing_api.dart';
import 'theme.dart';

/// C-01 "Connect to your parent": scan the parent's QR, or type the 6 digits.
/// Errors (C-01x) show on the same screen.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key});
  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> with WidgetsBindingObserver {
  // Small camera picture (640×480) + QR only: light work for older phones.
  final camera = MobileScannerController(formats: const [BarcodeFormat.qrCode], cameraResolution: const Size(640, 480));
  final codeCtl = TextEditingController();
  final focus = FocusNode();

  PairError? error;
  String? qrNote; // the camera saw a QR that isn't a GoPlay code
  String? lastQr; // a scanned code that failed: don't try it again on every camera frame
  bool busy = false, done = false;
  DateTime? waitUntil; // after too many tries
  Timer? waitTick;

  String get code => codeCtl.text;
  bool get waiting => waitUntil != null && DateTime.now().isBefore(waitUntil!);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    waitTick?.cancel();
    codeCtl.dispose();
    focus.dispose();
    camera.dispose();
    super.dispose();
  }

  /// Back from Android Settings after "allow camera": try the camera again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && camera.value.error != null && !done) {
      camera.start().catchError((_) {}).whenComplete(() => mounted ? setState(() {}) : null);
    }
  }

  void onDetect(BarcodeCapture cap) {
    if (busy || done || waiting) return;
    for (final b in cap.barcodes) {
      final c = b.rawValue == null ? null : codeFromQr(b.rawValue!);
      if (c == null) continue;
      if (c == lastQr) return; // this one already failed
      lastQr = c;
      codeCtl.text = c;
      connect(); // a QR connects at once
      return;
    }
    if (qrNote == null) setState(() => qrNote = "This QR isn't a GoPlay code. Scan the one on your parent's phone.");
  }

  Future<void> connect() async {
    if (code.length != 6 || busy || waiting) return;
    focus.unfocus();
    setState(() {
      busy = true;
      error = null;
      qrNote = null;
    });
    try {
      final p = await PairingApi.connect(code);
      await Store.save(p);
      done = true;
      unawaited(camera.stop().catchError((_) {}));
      if (!mounted) return;
      // Connected: no way back to this screen (C-01s has no Back).
      await Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => HiScreen(p)), (_) => false);
    } on PairError catch (e) {
      if (!mounted) return;
      setState(() => error = e);
      if (e.code == 'TOO_MANY_REQUESTS') startWait(e.retryAfter ?? const Duration(minutes: 15));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void startWait(Duration d) {
    waitUntil = DateTime.now().add(d);
    waitTick?.cancel();
    waitTick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!waiting) {
        t.cancel();
        waitUntil = null;
        error = null;
      }
      setState(() {});
    });
  }

  String waitLabel() {
    final left = waitUntil!.difference(DateTime.now());
    final m = left.inMinutes, s = left.inSeconds % 60;
    return 'Wait $m:${s.toString().padLeft(2, '0')}';
  }

  void needHelp() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (c) => const _HelpSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final canConnect = code.length == 6 && !waiting;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: BackSquareButton(onTap: busy ? null : () => Navigator.of(context).maybePop()),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Column(children: [
                  const Text('Connect to your parent',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: navy)),
                  const SizedBox(height: 6),
                  const Text('Ask Mum or Dad to open GoPlay and show you the code.',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: grey, height: 1.35)),
                  const SizedBox(height: 18),
                  _camera(),
                  if (qrNote != null) ...[
                    const SizedBox(height: 8),
                    Text(qrNote!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: red, fontWeight: FontWeight.w700)),
                  ],
                  const SizedBox(height: 20),
                  const _OrDivider(),
                  const SizedBox(height: 16),
                  _boxes(),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.error, color: red, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(error!.message,
                            style: const TextStyle(fontSize: 15, color: red, fontWeight: FontWeight.w700, height: 1.3)),
                      ),
                    ]),
                  ],
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: needHelp,
                    child: const Text('❓  Need help?', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: blue)),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: BigButton(waiting ? waitLabel() : 'Connect', busy: busy, onTap: canConnect ? connect : null),
            ),
          ]),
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
              child: _scanner(),
            ),
          ),
        ),
      );

  Widget _scanner() => MobileScanner(
            controller: camera,
            onDetect: onDetect,
            placeholderBuilder: (_) => const ColoredBox(color: Color(0xFF26324D)),
            errorBuilder: (_, e) => _cameraOff(e),
            overlayBuilder: (_, _) => const _ScanOverlay(),
          );

  /// C-01x: the child said no to the camera (or there is no camera). Typing still works.
  Widget _cameraOff(MobileScannerException e) {
    final denied = e.errorCode == MobileScannerErrorCode.permissionDenied;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF0F3F7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFCDD4DE), width: 2),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('📷', style: TextStyle(fontSize: 40)),
        const SizedBox(height: 10),
        Text(denied ? 'The camera is off' : "The camera isn't working",
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy)),
        const SizedBox(height: 6),
        if (denied)
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Text('Type the code instead, or ', style: TextStyle(fontSize: 15, color: grey)),
            GestureDetector(
              onTap: Device.openAppSettings,
              child: const Text('allow camera', style: TextStyle(fontSize: 15, color: blue, fontWeight: FontWeight.w800)),
            ),
          ])
        else
          const Text('Type the code instead.', style: TextStyle(fontSize: 15, color: grey)),
      ]),
    );
  }

  /// Six boxes. A hidden text field on top takes the typing (number keyboard).
  Widget _boxes() {
    final bad = error != null && error!.code != 'NETWORK' && error!.code != 'SERVER_ERROR';
    final next = code.length.clamp(0, 5);
    return SizedBox(
      height: 68,
      child: Stack(children: [
        Row(children: [
          for (var i = 0; i < 6; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: _Box(i < code.length ? code[i] : '', active: focus.hasFocus && i == next, bad: bad),
              ),
            ),
        ]),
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
                if (!waiting) error = null; // editing a digit takes the red away
                lastQr = null;
                if (v.length == 6) focus.unfocus();
              }),
              onSubmitted: (_) => connect(),
              decoration: const InputDecoration(border: InputBorder.none, counterText: ''),
            ),
          ),
        ),
      ]),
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
        child: Text(digit, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy)),
      );
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) => const Row(children: [
        Expanded(child: Divider(color: line, thickness: 2)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('OR TYPE THE CODE',
              style: TextStyle(fontSize: 13, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: Color(0xFF9AA5B4))),
        ),
        Expanded(child: Divider(color: line, thickness: 2)),
      ]);
}

/// White corners + "Point at the QR code" on top of the camera picture.
class _ScanOverlay extends StatelessWidget {
  const _ScanOverlay();

  @override
  Widget build(BuildContext context) => Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: _Corners())),
        Align(
          alignment: Alignment.topCenter,
          child: Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(color: const Color(0x99404A60), borderRadius: BorderRadius.circular(12)),
            child: const Text('Point at the QR code', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
          ),
        ),
      ]);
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

/// "Need help?" — how the child gets the code.
class _HelpSheet extends StatelessWidget {
  const _HelpSheet();

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: blue, shape: BoxShape.circle),
              child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, color: navy, height: 1.4))),
          ]),
        );
    return PhoneWidth(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(width: 44, height: 5, decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(3))),
          ),
          const SizedBox(height: 18),
          const Text('Connect in 3 steps', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy)),
          const SizedBox(height: 16),
          step(1, 'Ask Mum or Dad to open GoPlay on their phone.'),
          step(2, 'They tap "Connect a phone". A QR code and 6 digits show up.'),
          step(3, 'Point this camera at the QR code, or type the 6 digits here.'),
          const SizedBox(height: 6),
          BigButton('Got it', onTap: () => Navigator.of(context).pop()),
        ]),
      ),
    );
  }
}
