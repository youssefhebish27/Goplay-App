import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api.dart';
import '../lang.dart';
import '../live.dart';
import '../theme.dart';
import '../widgets.dart';
import '../setup.dart';
import '../store.dart';
import 'child_mode_screens.dart';
import 'home_screen.dart';
import 'reward_screen.dart';
import 'setup_exit.dart';

// Copied from the parent pairing module (goplay-pairing-parent), now in English + Arabic.
/// P-11 "Connect Ali" (Step 4 of 4): QR + 6 digits for the child phone.
/// The phone joined (live, or the check every 3 s) → P-11b. After 5 min → P-11x (Code expired).
/// Back → P-09 Reward Shop. Android back closes the app (the next launch opens P-11 again).
/// "This phone" tab → P-12: Start Child Mode → C-04c (the child uses the parent's phone).
class ConnectScreen extends StatefulWidget {
  final Child child;
  final bool fromHome; // opened with Connect on a Home card: back goes to Home
  const ConnectScreen(this.child, {super.key, this.fromHome = false});

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> with WidgetsBindingObserver {
  PairingCode? code;
  String? error;
  bool loading = false;
  Duration left = Duration.zero;
  Timer? tick, poll;
  StreamSubscription<LiveEvent>? joined;
  bool resumed = true;
  bool thisPhone = false; // P-12

  String get name => widget.child.name;
  bool get expired => code != null && left <= Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Live.start(); // the server says "connected" the moment the child's phone joins; the 3 s check is the backup
    joined = Live.changes(widget.child.id).listen((_) => _check());
    _newCode();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    joined?.cancel();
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
      final c = await Setup.code(widget.child.id);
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
      final devices = await Api.devices(widget.child.id);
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

  ChildModeKid get _kid => ChildModeKid(
    childId: widget.child.id,
    name: name,
    character: widget.child.character,
    callMe: Setup.draft.kidsCallMe ?? callNames.first,
  );

  /// P-12 Start Child Mode → C-04c. Setup is finished; leaving Child Mode needs the Parent PIN (C-20).
  Future<void> _startChildMode() async {
    tick?.cancel();
    poll?.cancel();
    await ChildModeStore.start(widget.child.id);
    if (mounted) goTo(context, childModeStart(_kid));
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
    final back = widget.fromHome
        ? () => goTo(context, const HomeScreen())
        : () => goTo(context, RewardShopScreen(widget.child));
    final body = Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(
                tr('Connect $name', 'اربط $name'),
                onBack: back,
                end: !widget.fromHome && Setup.draft.fromHome
                    ? CloseSquareButton(onTap: () => leaveSetup(context))
                    : null,
              ),
              const StepBar(4),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Column(
                    children: [
                      _PhoneToggle(thisPhone: thisPhone, onChanged: (v) => setState(() => thisPhone = v)),
                      const SizedBox(height: 18),
                      if (thisPhone)
                        ThisPhoneView(_kid)
                      else if (c == null)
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
                            tr(
                              "On $name's phone: open GoPlay → I'm a Child → scan, or type this code",
                              'على موبايل $name: افتح GoPlay ← أنا طفل ← امسح الكود، أو اكتب الرقم ده',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13.5, color: grey, height: 1.35),
                          ),
                        const SizedBox(height: 10),
                        _Digits(c.code, faded: expired),
                        const SizedBox(height: 14),
                        if (expired) ...[
                          Chip2(
                            tr('Code expired', 'الكود انتهى'),
                            icon: Icons.schedule,
                            color: red,
                            background: Color(0xFFFDE3E3),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            tr(
                              "Get a new code and try again on $name's phone.",
                              'هات كود جديد وجرّب تاني على موبايل $name.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13.5, color: grey),
                          ),
                        ] else ...[
                          Chip2(
                            tr('Expires in ${_mmss(left)}', 'ينتهي بعد ${_mmss(left)}'),
                            icon: Icons.schedule,
                            color: amberText,
                            background: amberBg,
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _help,
                            icon: const Icon(Icons.help, color: red, size: 18),
                            label: Text(
                              tr("How do I connect $name's phone?", 'أربط موبايل $name إزاي؟'),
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
                child: thisPhone
                    ? YellowButton(tr('Start Child Mode 🚀', 'ابدأ وضع الطفل 🚀'), onTap: _startChildMode)
                    : BigButton(
                        tr('Get a new code', 'كود جديد'),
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
    // From Home: Back goes Home · inside "Add a child": one step back (or close the app the first time)
    return widget.fromHome
        ? PopScope(canPop: false, onPopInvokedWithResult: (didPop, _) => didPop ? null : back(), child: body)
        : SetupBack(onBack: back, child: body);
  }
}

String _mmss(Duration d) =>
    '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// "Child's phone | This phone" (P-11 / P-12).
class _PhoneToggle extends StatelessWidget {
  final bool thisPhone;
  final ValueChanged<bool> onChanged;
  const _PhoneToggle({required this.thisPhone, required this.onChanged});

  Widget _side(bool selected, IconData? icon, String text, VoidCallback onTap) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(13),
          boxShadow: selected ? const [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))] : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18, color: selected ? navy : grey), const SizedBox(width: 6)],
            Text(
              text,
              style: TextStyle(
                fontSize: 15,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                color: selected ? navy : grey,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    height: 50,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: const Color(0xFFEDEFF3), borderRadius: BorderRadius.circular(16)),
    child: Row(
      children: [
        _side(!thisPhone, Icons.phone_android, tr("Child's phone", 'موبايل الطفل'), () => onChanged(false)),
        _side(thisPhone, null, tr('This phone', 'الموبايل ده'), () => onChanged(true)),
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
    // bigger on a tall tablet screen (easier to scan from a phone), normal size on phones and in landscape
    final big = MediaQuery.sizeOf(context).height >= 900;
    final size = big ? 280.0 : 196.0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: QrImageView(
        data: data,
        size: size,
        padding: EdgeInsets.zero,
        errorCorrectionLevel: QrErrorCorrectLevel.H, // room for the logo in the middle
        eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: color),
        dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: color),
        embeddedImage: const AssetImage('assets/logo.png'),
        embeddedImageStyle: QrEmbeddedImageStyle(
          size: Size(size * 0.235, size * 0.235),
          color: faded ? const Color(0xFFC5CAD3) : null,
        ),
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
    textDirection: TextDirection.ltr, // a code reads left to right in Arabic too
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
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: faded ? const Color(0xFFB8BEC8) : navy,
              ),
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
      tr("Install GoPlay on $name's Android phone.", 'نزّل GoPlay على موبايل $name الأندرويد.'),
      tr('Open it and choose “I’m a Child”.', 'افتحه واختار «أنا طفل».'),
      tr('Scan this QR code or type the 6 digits.', 'امسح الـ QR ده أو اكتب الـ 6 أرقام.'),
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
              tr("Connect $name's phone in 3 steps", 'اربط موبايل $name في 3 خطوات'),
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
            BigButton(tr('Got it', 'تمام'), onTap: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
  }
}

class ConnectedScreen extends StatelessWidget {
  final Child child;
  final Device device;
  const ConnectedScreen(this.child, this.device, {super.key});

  @override
  Widget build(BuildContext context) {
    final name = child.name;
    ChildModeStore.stop(child.id); // the child has a phone of his own now: Child Mode moves there
    return CloseAppOnBack(
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                TopBar(tr('Connect $name', 'اربط $name'), onBack: () => goTo(context, ConnectScreen(child))),
                const StepBar(4),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Column(
                      children: [
                        const _SuccessIcon(),
                        const SizedBox(height: 18),
                        Text(
                          tr("$name's phone is connected!", 'موبايل $name اتربط!'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: navy),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr(
                            "Now finish the protection setup on $name's phone.",
                            'دلوقتي كمّل تجهيز الحماية على موبايل $name.',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14.5, color: grey),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(color: Color(0x10000000), blurRadius: 10, offset: Offset(0, 3)),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAF3FC),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.phone_android, color: navy),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr("$name's phone", 'موبايل $name'),
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(device.details, style: const TextStyle(fontSize: 13, color: grey)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Chip2(tr('● Connected', '● متربط'), color: green, background: greenBg, small: true),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(18)),
                          child: Row(
                            children: [
                              const Text('👉', style: TextStyle(fontSize: 22)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  tr(
                                    "Keep $name's phone with you — next you give it the permissions.",
                                    'خلّي موبايل $name معاك — الخطوة الجاية تدّيله الصلاحيات.',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: amberText,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: BigButton(tr('Go to Home', 'روح للرئيسية'), onTap: () => goTo(context, const HomeScreen())),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The light-blue rounded square with the green tick and two little sparkles.
class _SuccessIcon extends StatelessWidget {
  const _SuccessIcon();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 104,
    height: 104,
    child: Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFD9ECFA),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: navy, width: 3.5),
          ),
        ),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFF22B45E),
              shape: BoxShape.circle,
              border: Border.all(color: navy, width: 3),
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 38),
          ),
        ),
        const Positioned(
          right: 16,
          top: 12,
          child: Text('✦', style: TextStyle(fontSize: 18, color: Color(0xFFF2A922))),
        ),
        const Positioned(
          left: 16,
          bottom: 16,
          child: Text('✦', style: TextStyle(fontSize: 12, color: Color(0xFFF2A922))),
        ),
      ],
    ),
  );
}
