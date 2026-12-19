// P-13 Parent Home: "Good evening, Mariam 👋" and one card for each child with his hero, his state
// (open, time's up, locked by you, protection off, no phone) and one button for the most useful action.
// P-13b: the other card states · P-13e: no children yet · + adds a child (max 5).
// Live data: loaded on open, on pull-down, every 30 seconds and after every action.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../live.dart';
import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';
import '../fun.dart';
import 'add_child_screen.dart';
import 'child_detail_screen.dart';
import 'parent_tabs.dart';
import 'settings_screens.dart';
import 'child_mode_screens.dart';
import 'connect_screen.dart';

const _maxChildren = 5;

/// One child with everything his card needs.
class _Kid {
  final Child child;
  final ScreenTime time;
  final bool childMode; // the child uses this phone (P-12)
  Device? get device => time.device;
  _Kid(this.child, this.time, this.childMode);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with LiveReload {
  Me? me;
  List<_Kid>? kids;
  String? error;
  int tab = 0; // 0 Home · 1 Settings
  Timer? refresh;
  int _asked = 0;
  int unread = 0; // the red number on the bell
  StreamSubscription<LiveEvent>? notices;
  static const _device = MethodChannel('goplay_test/device');

  @override
  void initState() {
    super.initState();
    final ready = HomeData.ready; // read while the logo played: Home opens already filled
    HomeData.ready = null;
    if (ready != null) _show(ready);
    _load(quiet: ready != null);
    listenLive(() => _load(quiet: true)); // live: a phone locked, a hero changed, time used …
    // A new bell item: a phone notification on this (the parent's) phone, and the bell number goes up
    notices = Live.events.where((e) => e.type == 'notification').listen((e) {
      final n = Notice.fromJson({...e.data, 'readAt': null});
      final (emoji, title, text) = NoticeCard.text(n);
      final alert = n.type == 'PROTECTION_OFF';
      // the phone notification (in the background it pops up and rings; while GoPlay is open it goes in quietly
      // and the phone rings + buzzes from GoPlay itself) …
      unawaited(
        _device.invokeMethod('notify', {'id': n.id, 'title': title, 'text': text, 'alert': alert}).catchError((_) {}),
      );
      // … and, while GoPlay is on the screen, our own card slides down from the top (Xiaomi shows nothing)
      if (mounted && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        showTopNotice(
          context,
          emoji: emoji,
          title: title,
          text: text,
          alert: alert,
          onTap: () => Navigator.of(context).push(fadeRoute<void>(const NotificationsScreen())),
        );
      }
      if (mounted) setState(() => unread++);
    });
    unawaited(_device.invokeMethod('askNotifications').catchError((_) {})); // Android 13+: allow notifications
    refresh = Timer.periodic(const Duration(seconds: 60), (_) => _load(quiet: true)); // backup
  }

  @override
  void dispose() {
    refresh?.cancel();
    notices?.cancel();
    super.dispose();
  }

  void _show(HomeData d) {
    me = d.me;
    kids = [for (final (c, t, mode) in d.kids) _Kid(c, t, mode)];
    unread = d.unread;
    error = null;
  }

  /// Lock / unlock / add time: the server's answer is the child's new state, so the card changes at once.
  void _changed(Child c, ScreenTime? now) {
    if (now != null) {
      setState(() => kids = [for (final k in kids!) k.child.id == c.id ? _Kid(now.child ?? c, now, k.childMode) : k]);
    }
    unawaited(_load(quiet: true));
  }

  /// Everything in one request (GET /home).
  Future<void> _load({bool quiet = false}) async {
    final n = ++_asked;
    if (!quiet) setState(() => error = null);
    try {
      final d = await Api.home();
      if (!mounted || n != _asked) return; // an older answer never replaces a newer one
      setState(() => _show(d));
      reloadAt([for (final k in d.kids) k.$2.changesAt], () => _load(quiet: true));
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
    canPop: tab == 0, // Back on another tab → the Home tab; on Home → leave the app
    onPopInvokedWithResult: (didPop, _) => didPop ? null : setState(() => tab = 0),
    child: Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: KeyedSubtree(
              key: ValueKey(tab),
              child: switch (tab) {
                0 => _home(),
                1 => ReviewsTab(kids: [for (final k in kids ?? <_Kid>[]) k.child.name.split(' ').first]),
                2 => const RewardsTab(),
                _ => SettingsTab(
                  me: me,
                  kids: [for (final k in kids ?? <_Kid>[]) (k.child, k.device)],
                  onChanged: () => _load(quiet: true),
                ),
              },
            ),
          ),
        ),
      ),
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
        height: 70,
        onDestinationSelected: (i) {
          HapticFeedback.selectionClick();
          setState(() => tab = i);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded, color: blue),
            label: tr('Home', 'الرئيسية'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.fact_check_outlined),
            selectedIcon: const Icon(Icons.fact_check_rounded, color: blue),
            label: tr('Reviews', 'المراجعة'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.card_giftcard_outlined),
            selectedIcon: const Icon(Icons.card_giftcard_rounded, color: blue),
            label: tr('Rewards', 'المكافآت'),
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
                      Navigator.of(context)
                          .push(fadeRoute<void>(const NotificationsScreen()))
                          .then((_) => _load(quiet: true)),
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    backgroundColor: red,
                    label: Text(unread > 9 ? '9+' : '$unread', style: const TextStyle(fontWeight: FontWeight.w800)),
                    child: Icon(
                      unread > 0 ? Icons.notifications_rounded : Icons.notifications_none_rounded,
                      color: navy,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // made with Google: no password yet (needed for email log in, Forgot PIN on a new phone, Delete account)
          if (!me!.hasPassword) ...[
            Pressable(
              onTap: () =>
                  Navigator.of(context)
                      .push(fadeRoute<void>(const ChangePasswordScreen(add: true)))
                      .then((_) => _load(quiet: true)),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0x552F80ED)),
                ),
                child: Row(
                  children: [
                    const Text('🔑', style: TextStyle(fontSize: 26)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Add a password', 'اعمل كلمة سر'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
                          ),
                          Text(
                            tr(
                              'You signed up with Google. A password lets you log in with your email too.',
                              'انت عامل الحساب بجوجل. كلمة السر بتخليك تدخل بالإيميل كمان.',
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: navy.withValues(alpha: 0.75),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: navy),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          // no phone number yet (Google sign-up doesn't ask for it): the kids' Call button needs it
          if (me!.phone == null && kids!.isNotEmpty) ...[
            Pressable(
              onTap: () =>
                  Navigator.of(context).push(fadeRoute<bool>(AccountScreen(me!))).then((_) => _load(quiet: true)),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3D6),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0x55E0A100)),
                ),
                child: Row(
                  children: [
                    const Text('📞', style: TextStyle(fontSize: 26)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Add your phone number', 'ضيف رقم تليفونك'),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
                          ),
                          Text(
                            tr(
                              'So your kids can call you from a locked phone.',
                              'عشان ولادك يقدروا يكلموك والتليفون مقفول.',
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: navy.withValues(alpha: 0.75),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: navy),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (kids!.isEmpty) _NoChildren(onAdd: _addChild),
          for (final (i, k) in kids!.indexed)
            PopIn(
              key: ValueKey(k.child.id),
              delay: 70 * i,
              child: _ChildCard(k, callMe: me!.kidsCallMe ?? callNames.first, changed: (now) => _changed(k.child, now)),
            ),
        ],
      ),
    );
  }
}

class _ChildCard extends StatefulWidget {
  final _Kid kid;
  final String callMe;
  final ValueChanged<ScreenTime?> changed; // the new state, or null = read it again
  const _ChildCard(this.kid, {required this.callMe, required this.changed});

  @override
  State<_ChildCard> createState() => _ChildCardState();
}

class _ChildCardState extends State<_ChildCard> {
  bool busy = false;

  Child get c => widget.kid.child;
  String get first => c.name.split(' ').first;

  /// Lock now / Unlock / Add time (the sheets live in child_detail_screen.dart, shared with P-15).
  Future<void> _do(Future<ScreenTime?> Function() flow) async {
    setState(() => busy = true);
    final now = await flow();
    if (now != null && mounted) widget.changed(now);
    if (mounted) setState(() => busy = false);
  }

  void _open() =>
      Navigator.of(context)
          .push(fadeRoute<void>(ChildDetailScreen(c, callMe: widget.callMe, time: widget.kid.time)))
          .then((_) => widget.changed(null));

  @override
  Widget build(BuildContext context) {
    final k = widget.kid, t = k.time, d = k.device;
    final noPhone = d == null;
    final protectionOff = d != null && !d.protectionOk;
    final state = t.lockState;

    // -> What the card says and which button it shows (P-13 / P-13b rules)
    String status;
    Color statusColor;
    String? sub;
    IconData? statusIcon; // a drawn icon before the status (the emoji ones look wrong on some phones)
    (String, VoidCallback, bool) button; // label, action, filled
    if (noPhone && k.childMode) {
      status = tr('🚀 Child Mode on this phone', '🚀 وضع الطفل على التليفون ده');
      statusColor = const Color(0xFF1B5FA8);
      sub = tr('No time limit in Child Mode', 'مفيش حد للوقت في وضع الطفل');
      button = (
        tr('Child Mode', 'وضع الطفل'),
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
      final until = t.lockedUntil;
      status = tr('🔒 Locked by you', '🔒 إنت قفلته');
      statusColor = red;
      final at = until == null ? null : timeOf(until);
      sub = at == null ? tr('Until you unlock it', 'لحد ما تفتحه') : tr('Until $at', 'لحد $at');
      sub = t.delivered
          ? '$sub · ✓ ${tr("$first's phone got it", 'وصل لتليفون $first')}'
          : '$sub · ⏳ ${tr("sending to $first's phone…", 'بيتبعت لتليفون $first…')}';
      button = (tr('Unlock', 'افتح'), () => _do(() => unlockFlow(context, c)), false);
    } else if (state == 'TIME_UP') {
      status = tr("🔒 Time's up", '🔒 الوقت خلص');
      statusColor = red;
      button = (tr('+ Add time', '+ زوّد وقت'), () => _do(() => addTimeFlow(context, c)), true);
    } else if (state == 'SCHEDULE') {
      status = '🌙 ${known(t.scheduleName ?? tr('Quiet time', 'وقت راحة'))}';
      statusColor = purple;
      sub = t.scheduleEnd == null ? null : tr('Opens at ${clockTime(t.scheduleEnd!)}', 'هيفتح ${clockTime(t.scheduleEnd!)}');
      button = (tr('Unlock', 'افتح'), () => _do(() => openFlow(context, c, t)), false);
    } else if (t.openUntil != null) {
      // opened by the parent during Bedtime: open until a time, then Bedtime locks it again
      final at = timeOf(t.openUntil!), name = known(t.scheduleName ?? tr('Quiet time', 'وقت راحة'));
      status = tr('● Open until $at', '● مفتوح لحد $at');
      statusColor = green;
      sub = t.scheduleEnd != null && clockTime(t.scheduleEnd!) == at
          ? tr('🌙 You opened it for all of $name', '🌙 إنت فتحته طول $name')
          : tr('🌙 Then $name locks it again', '🌙 وبعدها $name هيقفله تاني');
      button = (tr('🔒 Lock', '🔒 اقفل'), () => _do(() => lockAgainFlow(context, c, t)), false);
    } else {
      status = tr('● Open · ${hm(t.leftMin)} left', '● مفتوح · فاضل ${hm(t.leftMin)}');
      statusColor = green;
      button = (tr('🔒 Lock', '🔒 اقفل'), () => _do(() => lockFlow(context, c)), false);
    }
    // The phone stopped checking in (off, no internet, GoPlay removed): say so, instead of a stale "Open"
    final away = d?.away;
    if (away != null && !noPhone) {
      final ago = away.inHours >= 1
          ? tr('${away.inHours} h', '${away.inHours} ساعة')
          : tr('${away.inMinutes} min', '${away.inMinutes} دقيقة');
      if (state == 'OPEN' || protectionOff) {
        status = tr('Not seen for $ago', 'مش باين من $ago');
        statusIcon = Icons.wifi_off_rounded;
        statusColor = grey;
      }
      sub = tr(
        "$first's phone is off or offline. A lock reaches it when it's back.",
        'تليفون $first مقفول أو مفيهوش نت. القفل هيوصله أول ما يرجع.',
      );
    }

    final showUsage = !noPhone;
    final share = showUsage && t.allowedMin > 0 ? (t.usedMin / t.allowedMin).clamp(0.0, 1.0) : 0.0;

    return Pressable(
      onTap: _open, // P-14 Child detail
      child: Container(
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
                Hero(tag: 'hero-${c.id}', child: HeroAvatar(c.character, radius: 32)),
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
                      if (state == 'OPEN' && t.inUse && t.openUntil == null)
                        LiveUsage(
                          usedMin: t.usedMin,
                          allowedMin: t.allowedMin,
                          running: true,
                          builder: (_, _, left) => Text(
                            tr(
                              '● On the phone · ${clock(left, seconds: true)} left',
                              '● ماسك التليفون · فاضل ${clock(left, seconds: true)}',
                            ),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        )
                      else
                        Text.rich(
                          TextSpan(
                            children: [
                              if (statusIcon != null) ...[
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Icon(statusIcon, size: 17, color: statusColor),
                                ),
                                const TextSpan(text: ' '),
                              ],
                              TextSpan(text: status),
                            ],
                          ),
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
                  '📱 ${hm(t.usedMin)} of ${hm(t.allowedMin)} today',
                  '📱 ${hm(t.usedMin)} من ${hm(t.allowedMin)} النهارده',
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
