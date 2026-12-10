import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:goplay_lock/goplay_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../guard.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'child_screens.dart';

// Copied from the child pairing module (goplay-pairing/lib/protect_screen.dart) and joined to this app.
/// C-02 "Protect this phone": the permissions the lock module needs (4 required + 2 recommended).
/// Each Allow opens a help sheet (C-02h) → the right Android Settings page; coming back turns the row into ✓ Done.
/// Finish setup (the 4 required on) → C-02s All set. Android back stays here.
class ProtectScreen extends StatefulWidget {
  final ChildLink pairing;
  const ProtectScreen(this.pairing, {super.key});

  @override
  State<ProtectScreen> createState() => _ProtectScreenState();
}

class Perm {
  final String key, emoji, title, sub, sheetTitle, androidName;
  final List<String> steps;
  final bool required;
  final Color tile;
  const Perm(
    this.key,
    this.emoji,
    this.title,
    this.sub,
    this.tile, {
    required this.required,
    required this.sheetTitle,
    required this.androidName,
    required this.steps,
  });
}

const _app = 'GoPlay Test';

const perms = [
  Perm(
    'accessibility',
    '🛡️',
    'Lock instantly',
    'Accessibility',
    Color(0xFFE6F0FF),
    required: true,
    sheetTitle: 'Turn on "Lock instantly"',
    androidName: 'Android calls it Accessibility',
    steps: [
      'Tap Open settings, then Installed services (or Installed apps).',
      'Tap GoPlay protection ($_app) and switch it On.',
      'Tap Allow, then come back here.',
    ],
  ),
  Perm(
    'usage',
    '📊',
    'Count screen time',
    'Usage access',
    Color(0xFFFFEEE6),
    required: true,
    sheetTitle: 'Turn on "Count screen time"',
    androidName: 'Android calls it Usage access',
    steps: ['Tap Open settings.', 'Find $_app in the list and tap it.', 'Switch it On, then come back here.'],
  ),
  Perm(
    'overlay',
    '📱',
    'Show the lock screen',
    'Display over other apps',
    Color(0xFFE9F7FF),
    required: true,
    sheetTitle: 'Turn on "Show the lock screen"',
    androidName: 'Android calls it Display over other apps',
    steps: [
      'Tap Open settings.',
      'Switch "Allow permission" (or "Allow display over other apps") On.',
      'Come back here.',
    ],
  ),
  Perm(
    'battery',
    '🔋',
    'Keep GoPlay running',
    'Battery: no limits',
    Color(0xFFEAF8EA),
    required: true,
    sheetTitle: 'Turn on "Keep GoPlay running"',
    androidName: 'Android calls it Battery optimisation',
    steps: ['Tap Open settings.', 'Android asks "Let the app always run in background?"', 'Tap Allow — that\'s all.'],
  ),
  Perm(
    'notifications',
    '🔔',
    'Time warnings',
    'Notifications',
    Color(0xFFFFF5DC),
    required: true, // all 6 must be on to finish setup
    sheetTitle: 'Turn on "Time warnings"',
    androidName: 'Android calls it Notifications',
    steps: ['Tap Open settings.', 'Switch notifications On.', 'Come back here.'],
  ),
  Perm(
    'admin',
    '🔒',
    'Stop GoPlay being removed',
    'Device admin',
    Color(0xFFFFF1DC),
    required: true, // all 6 must be on to finish setup
    sheetTitle: 'Turn on "Stop GoPlay being removed"',
    androidName: 'Android calls it Device admin',
    steps: ['Tap Open settings.', 'Read the page and tap Activate.', 'Come back here.'],
  ),
];

final requiredPerms = perms.where((p) => p.required).toList();

class _ProtectScreenState extends State<ProtectScreen> with WidgetsBindingObserver {
  Map<String, bool> status = {};
  Map<String, bool>? reported; // what the server last heard
  int? androidMajor;
  Timer? poll;

  bool done(String k) => status[k] == true;
  int get requiredDone => requiredPerms.where((p) => done(p.key)).length;
  int get left => requiredPerms.length - requiredDone;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PhoneInfo.get().then((i) => androidMajor = int.tryParse(i.$2.split('.').first));
    _refresh();
    _startPoll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _refresh(); // back from Settings → the row turns ✓ Done
      Future.delayed(const Duration(milliseconds: 800), _refresh); // some switches land a moment later
      _startPoll();
    } else if (s == AppLifecycleState.paused) {
      poll?.cancel();
    }
  }

  void _startPoll() {
    poll?.cancel();
    poll = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
  }

  Future<void> _refresh() async {
    final s = await Guard.permissions();
    if (!mounted) return;
    if (!mapEquals(s, status)) setState(() => status = s);
    final r = {for (final p in perms) p.key: s[p.key] == true};
    if (!mapEquals(r, reported)) {
      reported = r;
      Guard.report(widget.pairing.deviceToken, r); // the parent sees "✓ Protected" when the 4 are on
    }
  }

  void _help(Perm p) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _HelpSheet(p, androidMajor: androidMajor),
  );

  @override
  Widget build(BuildContext context) {
    final name = widget.pairing.childName;
    final who = widget.pairing.kidsCallMe;
    return PopScope(
      canPop: false, // setup must be finished
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: SizedBox(
                    height: 48,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: BackSquareButton(onTap: () => goTo(context, ChildHiScreen(widget.pairing))),
                        ),
                        const Text(
                          'Protect this phone',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1CC),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Text('👪', style: TextStyle(fontSize: 22)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '$who: do this part with $name. Tap each one — we show you exactly what to switch on.',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF8A5A00),
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Required',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                            ),
                          ),
                          Text(
                            '$requiredDone of ${requiredPerms.length}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: requiredDone / requiredPerms.length,
                          minHeight: 9,
                          color: const Color(0xFF22C59A),
                          backgroundColor: const Color(0xFFE6E9EE),
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final p in requiredPerms) _row(p),
                      if (perms.any((p) => !p.required)) ...[
                        const SizedBox(height: 14),
                        const Text(
                          'RECOMMENDED',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: grey, letterSpacing: .5),
                        ),
                        for (final p in perms.where((p) => !p.required)) _row(p),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: BigButton(
                    left == 0 ? 'Finish setup' : 'Finish setup · $left left',
                    onTap: left == 0 ? () => goTo(context, AllSetScreen(widget.pairing)) : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(Perm p) {
    final ok = done(p.key);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.tile, borderRadius: BorderRadius.circular(13)),
            child: Text(p.emoji, style: const TextStyle(fontSize: 21)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.title,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: navy),
                ),
                Text(p.sub, style: const TextStyle(fontSize: 13, color: grey)),
              ],
            ),
          ),
          if (ok)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xFFE2F6EC), borderRadius: BorderRadius.circular(20)),
              child: const Text(
                '✓ Done',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF1F9D63)),
              ),
            )
          else
            SizedBox(
              height: 40,
              child: p.required
                  ? FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: blue,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _help(p),
                      child: const Text('Allow', style: TextStyle(fontWeight: FontWeight.w800)),
                    )
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: line, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _help(p),
                      child: const Text('Allow', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
            ),
        ],
      ),
    );
  }
}

/// C-02h: what to switch on, then Open settings.
class _HelpSheet extends StatelessWidget {
  final Perm p;
  final int? androidMajor;
  const _HelpSheet(this.p, {this.androidMajor});

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 12),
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
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: p.tile, borderRadius: BorderRadius.circular(14)),
                child: Text(p.emoji, style: const TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.sheetTitle,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: navy),
                    ),
                    Text(p.androidName, style: const TextStyle(fontSize: 13, color: grey)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < p.steps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: blue,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      p.steps[i],
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy),
                    ),
                  ),
                ],
              ),
            ),
          if (p.key == 'accessibility' && (androidMajor ?? 0) >= 13) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFF1CC), borderRadius: BorderRadius.circular(14)),
              child: const Text(
                '⚠️ Switch grey? App info → ⋮ → Allow restricted settings, then try again.',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF8A5A00)),
              ),
            ),
          ],
          if (p.key == 'accessibility') ...[
            const SizedBox(height: 10),
            const Text(
              '🔒 GoPlay only sees which app is opened, to lock the phone. It never reads messages or what is on the screen.',
              style: TextStyle(fontSize: 12.5, color: grey, height: 1.35),
            ),
          ],
          const SizedBox(height: 16),
          BigButton(
            'Open settings',
            onTap: () {
              Navigator.of(context).pop();
              GoplayLock.openSettings(p.key);
            },
          ),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Not now',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: blue),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// C-02s "You're all set, Ali!" — protection is on. Let's go → the child's screen (the Hub comes later).
class AllSetScreen extends StatelessWidget {
  final ChildLink link;
  const AllSetScreen(this.link, {super.key});

  String get _limit {
    final h = link.todayLimitMin ~/ 60, m = link.todayLimitMin % 60;
    return m == 0 ? '$h hour${h == 1 ? '' : 's'}' : (h == 0 ? '$m minutes' : '${h}h ${m}m');
  }

  @override
  Widget build(BuildContext context) {
    Widget line(String emoji, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: navy),
            ),
          ),
        ],
      ),
    );
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: FillScroll(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
              child: Column(
                children: [
                  const Spacer(),
                  heroPicture(link.character, 170),
                  const SizedBox(height: 18),
                  Text(
                    "You're all set, ${link.childName}!",
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
                  ),
                  const SizedBox(height: 6),
                  const Text('Your phone is protected now.', style: TextStyle(fontSize: 16, color: grey)),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                    child: Column(
                      children: [
                        line('⏰', 'You get $_limit a day on school days'),
                        line('📞', 'Calls always work, even when locked'),
                      ],
                    ),
                  ),
                  const Spacer(flex: 2),
                  BigButton("Let's go! 🚀", onTap: () => goTo(context, ChildReadyScreen(link))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
