import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'api.dart';
import 'connected_screen.dart';
import 'theme.dart';

/// P-11 "Connect Adam" (Step 4 of 4): QR + 6 digits for the child phone.
/// Checks every 3 s if the phone joined → P-11b. After 5 min → P-11x (Code expired).
class ConnectScreen extends StatefulWidget {
  final Child child;
  const ConnectScreen(this.child, {super.key});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> with WidgetsBindingObserver {
  PairingCode? code;
  String? error;
  bool loading = false;
  Duration left = Duration.zero;
  Timer? tick, poll;
  bool resumed = true;

  String get name => widget.child.name;
  bool get expired => code != null && left <= Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _newCode();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tick?.cancel();
    poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    resumed = state == AppLifecycleState.resumed;
    if (resumed) _check(); // back in the app → check at once
  }

  Future<void> _newCode() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final c = await Api.newCode();
      if (!mounted) return;
      setState(() => code = c);
      _startTimers();
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'DEVICE_ALREADY_PAIRED') return _check(); // joined meanwhile → P-11b
      setState(() => error = e.friendly);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _startTimers() {
    tick?.cancel();
    poll?.cancel();
    _updateLeft();
    tick = Timer.periodic(const Duration(seconds: 1), (_) => _updateLeft());
    poll = Timer.periodic(const Duration(seconds: 3), (_) {
      if (resumed) _check();
    });
  }

  void _updateLeft() {
    final l = code!.expiresAt.difference(DateTime.now());
    setState(() => left = l.isNegative ? Duration.zero : l);
    if (expired) tick?.cancel(); // keep polling a little: a phone may have joined in the last second
  }

  bool _checking = false;
  Future<void> _check() async {
    if (_checking || !mounted) return;
    _checking = true;
    try {
      final devices = await Api.devices();
      if (devices.isNotEmpty && mounted) {
        tick?.cancel();
        poll?.cancel();
        await Navigator.of(context)
            .pushReplacement(MaterialPageRoute(builder: (_) => ConnectedScreen(widget.child, devices.first)));
      } else if (expired) {
        poll?.cancel();
      }
    } on ApiError {
      // the next check tries again
    } finally {
      _checking = false;
    }
  }

  void _help() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _HelpSheet(name),
  );

  @override
  Widget build(BuildContext context) {
    final c = code;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar('Connect $name'),
              const _Steps(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Column(
                    children: [
                      _PhoneToggle(name),
                      const SizedBox(height: 18),
                      if (c == null)
                        SizedBox(
                          height: 300,
                          child: Center(
                            child: error == null
                                ? const CircularProgressIndicator()
                                : Text(
                                    error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 15, color: red),
                                  ),
                          ),
                        )
                      else ...[
                        _QrCard(c.qr, faded: expired),
                        const SizedBox(height: 14),
                        if (!expired)
                          Text(
                            "On $name's phone: open GoPlay → I'm a Child → scan, or type this code",
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13.5, color: grey, height: 1.35),
                          ),
                        const SizedBox(height: 10),
                        _Digits(c.code, faded: expired),
                        const SizedBox(height: 14),
                        if (expired) ...[
                          const Chip2('Code expired', icon: Icons.schedule, color: red, background: Color(0xFFFDE3E3)),
                          const SizedBox(height: 10),
                          Text(
                            "Get a new code and try again on $name's phone.",
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13.5, color: grey),
                          ),
                        ] else ...[
                          Chip2('Expires in ${_mmss(left)}', icon: Icons.schedule, color: amberText, background: amberBg),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _help,
                            icon: const Icon(Icons.help, color: red, size: 18),
                            label: Text(
                              "How do I connect $name's phone?",
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: blue),
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: BigButton(
                  'Get a new code',
                  icon: Icons.refresh,
                  outlined: !expired && error == null,
                  busy: loading,
                  onTap: _newCode,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _mmss(Duration d) => '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// The 4 blue bars + "Step 4 of 4".
class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
    child: Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(color: blue, borderRadius: BorderRadius.circular(3)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Step 4 of 4',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: grey),
        ),
      ],
    ),
  );
}

/// "Child's phone | This phone". Only the child's phone works in this module.
class _PhoneToggle extends StatelessWidget {
  final String name;
  const _PhoneToggle(this.name);

  @override
  Widget build(BuildContext context) => Container(
    height: 50,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: const Color(0xFFEDEFF3), borderRadius: BorderRadius.circular(16)),
    child: Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
              boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))],
            ),
            alignment: Alignment.center,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.phone_android, size: 18, color: navy),
                SizedBox(width: 6),
                Text(
                  "Child's phone",
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: () => toast(context, "Using this phone for $name comes later. Use $name's own phone."),
            child: const Center(
              child: Text(
                'This phone',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: grey),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _QrCard extends StatelessWidget {
  final String data;
  final bool faded;
  const _QrCard(this.data, {required this.faded});

  @override
  Widget build(BuildContext context) {
    final color = faded ? const Color(0xFFC5CAD3) : navy;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: QrImageView(
        data: data,
        size: 196,
        padding: EdgeInsets.zero,
        errorCorrectionLevel: QrErrorCorrectLevel.H, // room for the logo in the middle
        eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: color),
        dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: color),
        embeddedImage: const AssetImage('assets/logo.png'),
        embeddedImageStyle: QrEmbeddedImageStyle(size: const Size(46, 46), color: faded ? const Color(0xFFC5CAD3) : null),
      ),
    );
  }
}

class _Digits extends StatelessWidget {
  final String code;
  final bool faded;
  const _Digits(this.code, {required this.faded});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < code.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: faded ? const Color(0xFFEEF0F3) : line, width: 1.5),
            ),
            child: Text(
              code[i],
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: faded ? const Color(0xFFB8BEC8) : navy),
            ),
          ),
        ),
      ],
    ],
  );
}

/// P-11h "Connect Adam's phone in 3 steps".
class _HelpSheet extends StatelessWidget {
  final String name;
  const _HelpSheet(this.name);

  @override
  Widget build(BuildContext context) {
    final steps = [
      "Install GoPlay on $name's Android phone.",
      'Open it and choose "I\'m a Child".',
      'Scan this QR code or type the 6 digits.',
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              "Connect $name's phone in 3 steps",
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: navy),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: blue,
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        steps[i],
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: navy),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            BigButton('Got it', onTap: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
  }
}
