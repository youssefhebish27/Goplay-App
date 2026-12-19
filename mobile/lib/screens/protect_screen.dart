import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:goplay_lock/goplay_lock.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../guard.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'child_hub_screen.dart';
import 'child_screens.dart';
import '../lang.dart';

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

const _app = 'GoPlay';

/// Built each time (not const): the texts follow the language.
List<Perm> get perms => [
  Perm(
    'accessibility',
    '🛡️',
    tr('Lock instantly', 'القفل الفوري'),
    tr('Accessibility', 'إمكانية الوصول'),
    Color(0xFFE6F0FF),
    required: true,
    sheetTitle: tr('Turn on "Lock instantly"', 'شغّل "القفل الفوري"'),
    androidName: tr('Android calls it Accessibility', 'أندرويد بيسميها: إمكانية الوصول'),
    steps: [
      tr(
        'Tap Open settings, then Installed services (or Installed apps).',
        'دوس افتح الإعدادات، وبعدين الخدمات المثبتة (أو التطبيقات المثبتة).',
      ),
      tr('Tap $_app protection and switch it On.', 'دوس على $_app protection وشغّله.'),
      tr('Tap Allow, then come back here.', 'دوس سماح، وارجع هنا.'),
    ],
  ),
  Perm(
    'usage',
    '📊',
    tr('Count screen time', 'عدّ وقت الشاشة'),
    tr('Usage access', 'الوصول لبيانات الاستخدام'),
    Color(0xFFFFEEE6),
    required: true,
    sheetTitle: tr('Turn on "Count screen time"', 'شغّل "عدّ وقت الشاشة"'),
    androidName: tr('Android calls it Usage access', 'أندرويد بيسميها: الوصول لبيانات الاستخدام'),
    steps: [
      tr('Tap Open settings.', 'دوس افتح الإعدادات.'),
      tr('Find $_app in the list and tap it.', 'دوّر على $_app في القايمة ودوس عليه.'),
      tr('Switch it On, then come back here.', 'شغّله، وارجع هنا.'),
    ],
  ),
  Perm(
    'overlay',
    '📱',
    tr('Show the lock screen', 'إظهار شاشة القفل'),
    tr('Display over other apps', 'الظهور فوق التطبيقات التانية'),
    Color(0xFFE9F7FF),
    required: true,
    sheetTitle: tr('Turn on "Show the lock screen"', 'شغّل "إظهار شاشة القفل"'),
    androidName: tr('Android calls it Display over other apps', 'أندرويد بيسميها: الظهور فوق التطبيقات الأخرى'),
    steps: [
      tr('Tap Open settings.', 'دوس افتح الإعدادات.'),
      tr(
        'Switch "Allow permission" (or "Allow display over other apps") On.',
        'شغّل "السماح بالإذن" (أو "السماح بالظهور فوق التطبيقات الأخرى").',
      ),
      tr('Come back here.', 'ارجع هنا.'),
    ],
  ),
  Perm(
    'battery',
    '🔋',
    tr('Keep GoPlay running', 'خلّي GoPlay شغال'),
    tr('Battery: no limits', 'البطارية: من غير قيود'),
    Color(0xFFEAF8EA),
    required: true,
    sheetTitle: tr('Turn on "Keep GoPlay running"', 'شغّل "خلّي GoPlay شغال"'),
    androidName: tr('Android calls it Battery optimisation', 'أندرويد بيسميها: تحسين البطارية'),
    steps: [
      tr('Tap Open settings.', 'دوس افتح الإعدادات.'),
      tr(
        'Android asks "Let the app always run in background?"',
        'أندرويد هيسأل "تسيب التطبيق شغال في الخلفية على طول؟"',
      ),
      tr('Tap Allow — that\'s all.', 'دوس سماح، وبس كده.'),
    ],
  ),
  Perm(
    'notifications',
    '🔔',
    tr('Time warnings', 'تنبيهات الوقت'),
    tr('Notifications', 'الإشعارات'),
    Color(0xFFFFF5DC),
    required: true, // all 6 must be on to finish setup
    sheetTitle: tr('Turn on "Time warnings"', 'شغّل "تنبيهات الوقت"'),
    androidName: tr('Android calls it Notifications', 'أندرويد بيسميها: الإشعارات'),
    steps: [
      tr('Tap Open settings.', 'دوس افتح الإعدادات.'),
      tr('Switch notifications On.', 'شغّل الإشعارات.'),
      tr('Come back here.', 'ارجع هنا.'),
    ],
  ),
  Perm(
    'admin',
    '🔒',
    tr('Stop GoPlay being removed', 'منع مسح GoPlay'),
    tr('Device admin', 'مشرف الجهاز'),
    Color(0xFFFFF1DC),
    required: true, // all 6 must be on to finish setup
    sheetTitle: tr('Turn on "Stop GoPlay being removed"', 'شغّل "منع مسح GoPlay"'),
    androidName: tr('Android calls it Device admin', 'أندرويد بيسميها: مشرف الجهاز'),
    steps: [
      tr('Tap Open settings.', 'دوس افتح الإعدادات.'),
      tr('Read the page and tap Activate.', 'اقرا الصفحة ودوس تفعيل.'),
      tr('Come back here.', 'ارجع هنا.'),
    ],
  ),
];

List<Perm> get requiredPerms => perms.where((p) => p.required).toList();

/// After setup: the permissions the lock can't work without. If one goes off, the child goes back to this
/// screen and the parent is told. "Keep GoPlay running" is not here: MIUI switches it off again by itself
/// (after a restart or the screen turning off) while the lock keeps working.
const guardKeys = ['accessibility', 'usage', 'overlay', 'notifications', 'admin'];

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
      Guard.report(widget.pairing.deviceToken, r); // the parent sees tr("✓ Protected", '✓ محمي') when the 4 are on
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
    final who = known(widget.pairing.kidsCallMe);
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
                        Text(
                          tr('Protect this phone', 'احمي التليفون ده'),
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
                      if (widget.pairing.character != null) ...[
                        Center(
                          child: HeroFace(
                            widget.pairing.character!,
                            size: MediaQuery.sizeOf(context).height < 640
                                ? 80
                                : 112, // short screens keep room for the list
                            mood: 'protect',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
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
                                tr(
                                  '$who: do this part with $name. Tap each one — we show you exactly what to switch on.',
                                  '$who: اعمل الجزء ده مع $name. دوس على كل واحدة، وهنوريك بالظبط تشغّل إيه.',
                                ),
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
                          Expanded(
                            child: Text(
                              tr('Required', 'مطلوب'),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                            ),
                          ),
                          Text(
                            tr('$requiredDone of ${requiredPerms.length}', '$requiredDone من ${requiredPerms.length}'),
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
                    left == 0
                        ? tr('Finish setup', 'خلّص التجهيز')
                        : tr('Finish setup · $left left', 'خلّص التجهيز · فاضل $left'),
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
              child: Text(
                tr('✓ Done', '✓ تمام'),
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
                      child: Text(tr('Allow', 'اسمح'), style: TextStyle(fontWeight: FontWeight.w800)),
                    )
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: navy,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: line, width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => _help(p),
                      child: Text(tr('Allow', 'اسمح'), style: TextStyle(fontWeight: FontWeight.w800)),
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
              child: Text(
                tr(
                  '⚠️ Switch grey? App info → ⋮ → Allow restricted settings, then try again.',
                  '⚠️ الزرار رمادي؟ معلومات التطبيق ← ⋮ ← السماح بالإعدادات المقيدة، وجرّب تاني.',
                ),
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Color(0xFF8A5A00)),
              ),
            ),
          ],
          if (p.key == 'accessibility') ...[
            const SizedBox(height: 10),
            Text(
              tr(
                '🔒 GoPlay only sees which app is opened, to lock the phone. It never reads messages or what is on the screen.',
                '🔒 GoPlay بيشوف بس أنهي أبلكيشن اتفتح، عشان يقفل التليفون. عمره ما بيقرا الرسايل ولا اللي على الشاشة.',
              ),
              style: TextStyle(fontSize: 12.5, color: grey, height: 1.35),
            ),
          ],
          const SizedBox(height: 16),
          BigButton(
            tr('Open settings', 'افتح الإعدادات'),
            onTap: () {
              Navigator.of(context).pop();
              GoplayLock.openSettings(p.key);
            },
          ),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                tr('Not now', 'مش دلوقتي'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: blue),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
