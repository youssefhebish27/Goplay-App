// P-13 Parent Home: "Good evening, Mariam 👋" and one card for each child with his hero, his state
// (open, time's up, locked by you, protection off, no phone) and one button for the most useful action.
// P-13b: the other card states · P-13e: no children yet · + adds a child (max 5).
// Live data: loaded on open, on pull-down, every 30 seconds and after every action.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../lang.dart';
import '../setup.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'add_child_screen.dart';
import 'child_mode_screens.dart';
import 'connect_screen.dart';
import 'start_screens.dart';

const _maxChildren = 5;

/// One child with everything his card needs.
class _Kid {
  final Child child;
  final Device? device;
  final ScreenTime? time;
  final bool childMode; // the child uses this phone (P-12)
  _Kid(this.child, this.device, this.time, this.childMode);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Me? me;
  List<_Kid>? kids;
  String? error;
  int tab = 0; // 0 Home · 1 Settings
  Timer? refresh;

  @override
  void initState() {
    super.initState();
    _load();
    refresh = Timer.periodic(const Duration(seconds: 30), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    refresh?.cancel();
    super.dispose();
  }

  /// Everything at once: the children first, then each child's phone and screen time side by side.
  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => error = null);
    try {
      final results = await Future.wait([Api.me(), Api.children()]);
      final m = results[0] as Me, children = results[1] as List<Child>;
      final list = await Future.wait([
        for (final c in children)
          () async {
            final r = await Future.wait([
              Api.devices(c.id).then((d) => d.firstOrNull),
              Api.screenTime(c.id).then<ScreenTime?>((t) => t).catchError((_) => null),
              ChildModeStore.uses(c.id),
            ]);
            return _Kid(c, r[0] as Device?, r[1] as ScreenTime?, r[2] as bool);
          }(),
      ]);
      if (mounted) {
        setState(() {
          me = m;
          kids = list;
          error = null;
        });
      }
    } on ApiError catch (e) {
      if (mounted && !quiet) setState(() => error = e.friendly);
    }
  }

  String get _hello {
    final h = DateTime.now().hour;
    if (h < 12) return tr('Good morning,', 'صباح الخير،');
    if (h < 17) return tr('Good afternoon,', 'مساء الخير،');
    return tr('Good evening,', 'مساء الخير،');
  }

  void _addChild() {
    if ((kids?.length ?? 0) >= _maxChildren) {
      toast(context, tr('You can add up to 5 children.', 'تقدر تضيف لحد 5 أطفال.'), error: true, above: 12);
      return;
    }
    // a fresh form for the new child; "they call you" is one name for all the children (saved on the parent)
    Setup.draft = ChildDraft()
      ..fromHome = true
      ..kidsCallMe = me?.kidsCallMe;
    goTo(context, const AddChildScreen());
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: tab == 0, // Back on Settings → the Home tab; on Home → leave the app
    onPopInvokedWithResult: (didPop, _) => didPop ? null : setState(() => tab = 0),
    child: Scaffold(
      body: SafeArea(child: PhoneWidth(child: tab == 0 ? _home() : _Settings(me))),
      floatingActionButton: tab == 0 && (kids?.isNotEmpty ?? false)
          ? FloatingActionButton(
              onPressed: _addChild,
              backgroundColor: blue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              tooltip: tr('Add a child', 'ضيف طفل'),
              child: const Icon(Icons.add, size: 30),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE3F0FD),
        height: 68,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded, color: blue),
            label: tr('Home', 'الرئيسية'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings, color: blue),
            label: tr('Settings', 'الإعدادات'),
          ),
        ],
      ),
    ),
  );

  Widget _home() {
    if (error != null && kids == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('📡', style: TextStyle(fontSize: 54)),
              const SizedBox(height: 10),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              BigButton(tr('Try again', 'جرّب تاني'), onTap: _load),
            ],
          ),
        ),
      );
    }
    if (kids == null) return const _HomeSkeleton();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _hello,
                      style: const TextStyle(fontSize: 15, color: grey, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${me!.name.split(' ').first} 👋',
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: navy),
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                child: IconButton(
                  padding: const EdgeInsets.all(12),
                  onPressed: () =>
                      toast(context, tr('Notifications come later.', 'الإشعارات جاية بعدين.'), info: true, above: 12),
                  icon: const Icon(Icons.notifications_none_rounded, color: navy, size: 28),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (kids!.isEmpty) _NoChildren(onAdd: _addChild),
          for (final k in kids!)
            _ChildCard(k, callMe: me!.kidsCallMe ?? callNames.first, changed: () => _load(quiet: true)),
        ],
      ),
    );
  }
}

/// "2h 10m" / "45m"
String _hm(int min) {
  final h = min ~/ 60, m = min % 60;
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

class _ChildCard extends StatefulWidget {
  final _Kid kid;
  final String callMe;
  final VoidCallback changed;
  const _ChildCard(this.kid, {required this.callMe, required this.changed});

  @override
  State<_ChildCard> createState() => _ChildCardState();
}

class _ChildCardState extends State<_ChildCard> {
  bool busy = false;

  Child get c => widget.kid.child;
  String get first => c.name.split(' ').first;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => busy = true);
    try {
      await action();
      HapticFeedback.lightImpact();
      if (mounted) toast(context, done, above: 12);
      widget.changed();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 12);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _lockNow() async {
    final minutes = await _choose<int>(tr("Lock $first's phone", 'اقفل تليفون $first'), [
      (tr('For 30 minutes', 'لمدة 30 دقيقة'), 30, '⏱️'),
      (tr('For 1 hour', 'لمدة ساعة'), 60, '⏳'),
      (tr('Until I unlock it', 'لحد ما أفتحه أنا'), -1, '🔒'),
    ]);
    if (minutes == null) return;
    await _run(
      () => Api.lock(c.id, minutes == -1 ? null : minutes),
      tr("$first's phone is locked 🔒", 'تليفون $first اتقفل 🔒'),
    );
  }

  Future<void> _addTime() async {
    final minutes = await _choose<int>(tr('Add time for $first today', 'زوّد وقت لـ $first النهارده'), [
      (tr('+15 minutes', '+15 دقيقة'), 15, '🌱'),
      (tr('+30 minutes', '+30 دقيقة'), 30, '🌿'),
      (tr('+1 hour', '+ساعة'), 60, '🌳'),
    ]);
    if (minutes == null) return;
    await _run(
      () => Api.addTime(c.id, minutes),
      tr('$first got ${_hm(minutes)} more ✓', '$first خد ${_hm(minutes)} زيادة ✓'),
    );
  }

  /// A small sheet with 3 choices.
  Future<T?> _choose<T>(String title, List<(String, T, String)> options) => showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(color: line, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
            ),
            const SizedBox(height: 12),
            for (final (label, value, emoji) in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: const Color(0xFFF4F7FB),
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    leading: Text(emoji, style: const TextStyle(fontSize: 24)),
                    title: Text(
                      label,
                      style: const TextStyle(fontWeight: FontWeight.w800, color: navy, fontSize: 16),
                    ),
                    onTap: () => Navigator.of(ctx).pop(value),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final k = widget.kid, t = k.time, d = k.device;
    final noPhone = d == null;
    final protectionOff = d != null && !d.protectionOk;
    final state = t?.lockState ?? 'NO_PHONE';

    // -> What the card says and which button it shows (P-13 / P-13b rules)
    String status;
    Color statusColor;
    String? sub;
    (String, VoidCallback, bool) button; // label, action, filled
    if (noPhone && k.childMode) {
      status = tr('🚀 Child Mode on this phone', '🚀 وضع الطفل على التليفون ده');
      statusColor = const Color(0xFF1B5FA8);
      sub = tr('No time limit in Child Mode', 'مفيش حد للوقت في وضع الطفل');
      button = (
        'Child Mode',
        () => goTo(
          context,
          childModeStart(ChildModeKid(childId: c.id, name: c.name, character: c.character, callMe: widget.callMe)),
        ),
        true,
      );
    } else if (noPhone) {
      status = tr('📵 No phone connected', '📵 مفيش تليفون متربط');
      statusColor = grey;
      sub = tr("Connect $first's phone to start", 'اربط تليفون $first عشان تبدأ');
      button = (tr('Connect', 'اربط'), () => goTo(context, ConnectScreen(c, fromHome: true)), true);
    } else if (protectionOff) {
      status = tr('⚠️ Protection is off', '⚠️ الحماية مقفولة');
      statusColor = red;
      sub = tr("Open GoPlay on $first's phone to fix it", 'افتح GoPlay على تليفون $first عشان تصلحها');
      button = (
        tr('Fix it', 'صلّحها'),
        () => toast(
          context,
          tr(
            "Open GoPlay on $first's phone and turn on what it asks for.",
            'افتح GoPlay على تليفون $first وشغّل اللي بيطلبه.',
          ),
          info: true,
          above: 12,
        ),
        false,
      );
    } else if (state == 'MANUAL') {
      final until = t!.lockedUntil;
      status = tr('🔒 Locked by you', '🔒 إنت قفلته');
      statusColor = red;
      final at = until == null ? null : TimeOfDay.fromDateTime(until).format(context);
      sub = at == null ? tr('Until you unlock it', 'لحد ما تفتحه') : tr('Until $at', 'لحد $at');
      sub = t.delivered
          ? '$sub · ✓ ${tr("$first's phone got it", 'وصل لتليفون $first')}'
          : '$sub · ⏳ ${tr("sending to $first's phone…", 'بيتبعت لتليفون $first…')}';
      button = (
        tr('Unlock', 'افتح'),
        () => _run(() => Api.unlock(c.id), tr("$first's phone is open", 'تليفون $first اتفتح')),
        false,
      );
    } else if (state == 'TIME_UP') {
      status = tr("🔒 Time's up", '🔒 الوقت خلص');
      statusColor = red;
      button = (tr('+ Add time', '+ زوّد وقت'), _addTime, true);
    } else if (state == 'SCHEDULE') {
      status = '🌙 ${t?.scheduleName ?? tr('Quiet time', 'وقت راحة')}';
      statusColor = purple;
      button = (tr('Lock now', 'اقفل دلوقتي'), _lockNow, false);
    } else {
      status = tr('● Open · ${_hm(t?.leftMin ?? 0)} left', '● مفتوح · فاضل ${_hm(t?.leftMin ?? 0)}');
      statusColor = green;
      button = (tr('🔒 Lock now', '🔒 اقفل دلوقتي'), _lockNow, false);
    }

    final showUsage = t != null && !noPhone;
    final share = showUsage && t.allowedMin > 0 ? (t.usedMin / t.allowedMin).clamp(0.0, 1.0) : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: protectionOff ? Border.all(color: red.withValues(alpha: 0.35), width: 1.5) : null,
        boxShadow: const [BoxShadow(color: Color(0x0F0B1B3F), blurRadius: 16, offset: Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HeroAvatar(c.character, radius: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // name and button on one line, the status under both (it gets the full width)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CardButton(button.$1, onTap: busy ? null : button.$2, filled: button.$3, busy: busy),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      status,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: statusColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showUsage) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: share,
                minHeight: 10,
                backgroundColor: const Color(0xFFE9EEF5),
                color: state == 'TIME_UP' ? red : blue,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                '📱 ${_hm(t.usedMin)} of ${_hm(t.allowedMin)} today',
                '📱 ${_hm(t.usedMin)} من ${_hm(t.allowedMin)} النهارده',
              ),
              style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w600),
            ),
          ],
          if (sub != null) ...[
            const SizedBox(height: 8),
            Text(sub, style: const TextStyle(fontSize: 13.5, color: grey)),
          ],
          if (c.character == null) ...[
            const SizedBox(height: 10),
            Chip2(
              tr('Waiting for $first to pick a hero', 'مستنيين $first يختار بطله'),
              color: const Color(0xFF4A3A99),
              background: const Color(0xFFF1ECFF),
              small: true,
            ),
          ],
          if (d != null) ...[
            const SizedBox(height: 6),
            Text(d.details, style: const TextStyle(fontSize: 12, color: grey)),
          ],
        ],
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool filled, busy;
  const _CardButton(this.label, {required this.onTap, required this.filled, required this.busy});

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: filled ? Colors.white : blue),
          )
        : Text(label, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900));
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    const pad = EdgeInsets.symmetric(horizontal: 14, vertical: 12);
    return filled
        ? FilledButton(
            style: FilledButton.styleFrom(backgroundColor: blue, shape: shape, padding: pad),
            onPressed: onTap,
            child: child,
          )
        : OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: navy,
              side: const BorderSide(color: line, width: 1.5),
              shape: shape,
              padding: pad,
            ),
            onPressed: onTap,
            child: child,
          );
  }
}

/// P-13e: no children yet.
class _NoChildren extends StatelessWidget {
  final VoidCallback onAdd;
  const _NoChildren({required this.onAdd});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
    child: Column(
      children: [
        const HeroAvatar(null, radius: 44),
        const SizedBox(height: 14),
        Text(
          tr('Add your first child', 'ضيف أول طفل'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 6),
        Text(
          tr('Then connect their phone to set screen time.', 'وبعدين اربط تليفونه عشان تظبط وقت الشاشة.'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: grey),
        ),
        const SizedBox(height: 18),
        BigButton(tr('+ Add a child', '+ ضيف طفل'), onTap: onAdd),
      ],
    ),
  );
}

/// Grey cards while Home loads (feels faster than a spinner).
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
    physics: const NeverScrollableScrollPhysics(),
    children: [
      _bar(90, 14),
      const SizedBox(height: 8),
      _bar(170, 28),
      const SizedBox(height: 22),
      for (var i = 0; i < 2; i++)
        Container(
          height: 150,
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
        ),
    ],
  );

  Widget _bar(double w, double h) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Container(
      width: w,
      height: h,
      decoration: BoxDecoration(color: const Color(0xFFE9EEF5), borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// P-31 Settings (small Part 1 version): the account and Log out.
class _Settings extends StatelessWidget {
  final Me? me;
  const _Settings(this.me);

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
    children: [
      Text(
        tr('Settings', 'الإعدادات'),
        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: const Color(0xFFE3F0FD),
              child: Text(
                (me?.name.isNotEmpty ?? false) ? me!.name[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: blue),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    me?.name ?? '',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: navy),
                  ),
                  Text(me?.email ?? '', style: const TextStyle(fontSize: 13.5, color: grey)),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      BigButton(
        tr('Log out', 'تسجيل خروج'),
        outlined: true,
        onTap: () async {
          await Api.logout();
          if (context.mounted) goTo(context, const WelcomeScreen());
        },
      ),
    ],
  );
}
