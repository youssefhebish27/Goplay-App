import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'reset.dart';
import 'connect_screen.dart';
import 'theme.dart';

/// P-15 "Adam's screen time" → P-16 Lock now sheet → P-15b "Locked by you" → Unlock now.
/// Asks the server every 3 s (while the app is open) so "Adam's phone got it" shows by itself.
/// The usage numbers are not real yet: the child phone doesn't send them in this module.
class ScreenTimeScreen extends StatefulWidget {
  final Child child;
  const ScreenTimeScreen(this.child, {super.key});

  @override
  State<ScreenTimeScreen> createState() => _ScreenTimeScreenState();
}

class _ScreenTimeScreenState extends State<ScreenTimeScreen> with WidgetsBindingObserver {
  ScreenTime? st;
  String? error;
  bool busy = false;
  Timer? poll;

  String get name => widget.child.name;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    poll = Timer.periodic(const Duration(seconds: 3), (_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    poll?.cancel();
    if (state == AppLifecycleState.resumed) {
      _load();
      poll = Timer.periodic(const Duration(seconds: 3), (_) => _load());
    }
  }

  bool _loading = false;
  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final s = await Api.screenTime();
      if (mounted) {
        setState(() {
          st = s;
          error = null;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.friendly);
    } finally {
      _loading = false;
    }
  }

  Future<void> _lockSheet() async {
    final minutes = await showModalBottomSheet<int?>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _LockSheet(name),
    );
    if (minutes == null) return; // closed without locking
    await _run(() => Api.lock(minutes == 0 ? null : minutes));
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      await _load();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = st;
    return ResetOnBack(
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                TopBar("$name's screen time", onBack: () => resetToWelcome(context)),
                Expanded(
                  child: s == null
                      ? Center(
                          child: error == null
                              ? const CircularProgressIndicator()
                              : Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 15, color: red),
                                  ),
                                ),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                          children: s.lockState == 'NO_PHONE'
                              ? _noPhone()
                              : s.lockedByParent
                              ? _locked(s)
                              : _open(s),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------- P-15: open ----------
  List<Widget> _open(ScreenTime s) => [
    _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Used today',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: grey),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  _hm(s.usedMin),
                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: navy),
                ),
              ),
              s.device?.protectionOk == true
                  ? const Chip2('✓ Protected', color: green, background: greenBg)
                  : const Chip2('Setup not finished', color: amberText, background: amberBg),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: s.allowedMin == 0 ? 0 : (s.usedMin / s.allowedMin).clamp(0, 1),
              minHeight: 10,
              color: blue,
              backgroundColor: const Color(0xFFE6E9EE),
            ),
          ),
          const SizedBox(height: 8),
          Text('of ${_hm(s.limitMin)} · +${s.earnedMin} min earned', style: const TextStyle(fontSize: 13.5, color: grey)),
        ],
      ),
    ),
    const SizedBox(height: 14),
    _LockButton("🔒  Lock $name's phone now", busy: busy, onTap: _lockSheet),
    const SizedBox(height: 6),
    _row('⏳', 'Daily limits', _limits(s)),
    _row('🌙', 'Schedules', _schedules(s)),
    _row('🎯', 'Missions earn time', '+${s.unlockMinutes} min each · max +${s.maxEarnedPerDayMin} a day'),
    const SizedBox(height: 16),
    const Row(
      children: [
        Expanded(
          child: Text(
            'Last 7 days',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: navy),
          ),
        ),
        Text('comes later', style: TextStyle(fontSize: 13, color: grey)),
      ],
    ),
    const SizedBox(height: 12),
    const _WeekBars(),
  ];

  // ---------- P-15b: locked by you ----------
  List<Widget> _locked(ScreenTime s) => [
    Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEFEBFF), Color(0xFFF6F3FF)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD8D0FA), width: 1.5),
      ),
      child: Column(
        children: [
          const Text('🔒', style: TextStyle(fontSize: 38)),
          const SizedBox(height: 4),
          const Text(
            'Locked by you',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy),
          ),
          const SizedBox(height: 2),
          s.lockedUntil == null
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'Until you unlock it',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: purple),
                  ),
                )
              : _Countdown(s.lockedUntil!, onDone: _load),
          if (s.lockedUntil != null)
            Text('Opens at ${_clock(s.lockedUntil!)}', style: const TextStyle(fontSize: 14, color: grey)),
          const SizedBox(height: 10),
          s.delivered
              ? Chip2("✓ $name's phone got it", color: green, background: greenBg)
              : Chip2("Sending to $name's phone…", color: amberText, background: amberBg),
        ],
      ),
    ),
    const SizedBox(height: 14),
    BigButton('Unlock now', outlined: true, busy: busy, onTap: () => _run(Api.unlock)),
    const SizedBox(height: 6),
    _row('⏳', 'Daily limits', _limits(s)),
    _row('🌙', 'Schedules', _schedules(s)),
    const SizedBox(height: 10),
    Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFE6F1FC), borderRadius: BorderRadius.circular(16)),
      child: const Row(
        children: [
          Icon(Icons.info, color: blue, size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              "Calls still work. Missions can't open this lock.",
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Color(0xFF1565C0)),
            ),
          ),
        ],
      ),
    ),
  ];

  // ---------- the phone was unpaired ----------
  List<Widget> _noPhone() => [
    const SizedBox(height: 60),
    const Text('📱', textAlign: TextAlign.center, style: TextStyle(fontSize: 54)),
    const SizedBox(height: 10),
    Text(
      "$name's phone isn't connected",
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: navy),
    ),
    const SizedBox(height: 22),
    BigButton(
      "Connect $name's phone",
      onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ConnectScreen(widget.child))),
    ),
  ];

  Widget _row(String emoji, String title, String sub) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: () => toast(context, '$title comes in the next module.'),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFFF0F2F6), borderRadius: BorderRadius.circular(14)),
            child: Text(emoji, style: const TextStyle(fontSize: 22)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                ),
                Text(sub, style: const TextStyle(fontSize: 13.5, color: grey)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: navy),
        ],
      ),
    ),
  );

  String _limits(ScreenTime s) => '${_hm(s.schoolDayLimitMin)} school days · ${_hm(s.weekendLimitMin)} weekend';
  String _schedules(ScreenTime s) => s.scheduleNames.isEmpty ? 'None yet' : s.scheduleNames.join(' · ');
}

String _hm(int min) {
  final h = min ~/ 60, m = min % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

String _two(int n) => n.toString().padLeft(2, '0');
String _clock(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 12, offset: Offset(0, 3))],
    ),
    child: child,
  );
}

/// The purple "Lock Adam's phone now" / "Lock now" button.
class _LockButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool busy;
  const _LockButton(this.label, {required this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) => Container(
    height: 58,
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [purpleLight, purple]),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [BoxShadow(color: Color(0x405B45D9), blurRadius: 12, offset: Offset(0, 5))],
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: busy ? null : onTap,
        child: Center(
          child: busy
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
              : Text(
                  label,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                ),
        ),
      ),
    ),
  );
}

/// 42:10 — only this text redraws every second.
class _Countdown extends StatefulWidget {
  final DateTime until;
  final VoidCallback onDone;
  const _Countdown(this.until, {required this.onDone});

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  Timer? t;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!widget.until.isAfter(DateTime.now())) {
        t?.cancel();
        widget.onDone(); // the lock ended → the page goes back to open
      }
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var left = widget.until.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    final h = left.inHours, m = left.inMinutes % 60, sec = left.inSeconds % 60;
    final text = h > 0 ? '$h:${_two(m)}:${_two(sec)}' : '${_two(m)}:${_two(sec)}';
    return RepaintBoundary(
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 46,
          fontWeight: FontWeight.w900,
          color: purple,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// Last 7 days: empty bars for now (the child phone doesn't send usage yet).
class _WeekBars extends StatelessWidget {
  const _WeekBars();

  @override
  Widget build(BuildContext context) {
    const names = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final today = DateTime.now().weekday % 7; // Sunday = 0
    final days = [for (var i = 6; i >= 0; i--) names[(today - i + 7) % 7]];
    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 7; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Container(
                    height: 70,
                    decoration: BoxDecoration(
                      color: i == 6 ? const Color(0xFFBFDDF8) : const Color(0xFFE8EDF3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    days[i],
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: grey),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// P-16 "Lock Adam's phone": 30 min · 1 hour · until I unlock it. Returns 30 / 60 / 0 (= until unlocked).
class _LockSheet extends StatefulWidget {
  final String name;
  const _LockSheet(this.name);

  @override
  State<_LockSheet> createState() => _LockSheetState();
}

class _LockSheetState extends State<_LockSheet> {
  int pick = 60;

  @override
  Widget build(BuildContext context) {
    const options = [(30, 'For 30 minutes'), (60, 'For 1 hour'), (0, 'Until I unlock it')];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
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
              "Lock ${widget.name}'s phone",
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy),
            ),
            const SizedBox(height: 4),
            const Text("He can still make phone calls. Missions can't open it.", style: TextStyle(fontSize: 14, color: grey)),
            const SizedBox(height: 16),
            for (final (value, label) in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => pick = value),
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: pick == value ? blue : line, width: pick == value ? 2 : 1.5),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          pick == value ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                          color: pick == value ? blue : const Color(0xFFB8BEC8),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          label,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            _LockButton('🔒  Lock now', onTap: () => Navigator.of(context).pop(pick)),
          ],
        ),
      ),
    );
  }
}
