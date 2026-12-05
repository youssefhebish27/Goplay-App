import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';
import 'package:goplay_lock/goplay_lock.dart';

const navy = Color(0xFF0B1B3F);
const blue = Color(0xFF1E88E5);
const green = Color(0xFF22C38E);
const grey = Color(0xFF7A8699);

/// C-02 "Protect this phone". For this test app the bottom button is Lock now
/// (instead of Finish setup), with a lock timer under the permissions.
class ProtectScreen extends StatefulWidget {
  const ProtectScreen({super.key});
  @override
  State<ProtectScreen> createState() => _ProtectScreenState();
}

class _Perm {
  final String key, emoji, title, sub;
  final Color tile;
  const _Perm(this.key, this.emoji, this.title, this.sub, this.tile);
}

const _perms = [
  _Perm('accessibility', '🛡️', 'Lock instantly', 'Accessibility', Color(0xFFE6F0FF)),
  _Perm('usage', '📊', 'Count screen time', 'Usage access', Color(0xFFFFEEE6)),
  _Perm('overlay', '📱', 'Show the lock screen', 'Display over other apps', Color(0xFFE9F7FF)),
  _Perm('battery', '🔋', 'Keep GoPlay running', 'Battery: no limits', Color(0xFFEAF8EA)),
  _Perm('notifications', '🔔', 'Time warnings', 'Notifications', Color(0xFFFFF5DC)),
  _Perm('admin', '🔒', 'Stop GoPlay being removed', 'Device admin', Color(0xFFFFF1DC)),
];

/// Lock timer choices in minutes; null = until unlocked.
const _timers = <int?>[1, 5, 15, 30, 60, null];

/// Bedtime timer choices in minutes.
const _bedTimers = <int>[1, 5, 15, 30, 60];
const _days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN']; // DateTime.weekday 1..7
const indigo = Color(0xFF3F3D9E);

class _ProtectScreenState extends State<ProtectScreen> with WidgetsBindingObserver {
  Map<String, bool> perms = {};
  Map<String, dynamic> st = {};
  StreamSubscription? sub;
  Timer? poll;
  int version = 1;
  int? minutes = 1; // the lock timer
  // After Reset: permissions Android won't let an app switch off by itself (usage, overlay, battery,
  // notifications) show Allow again; tapping Allow opens their page, and they turn Done when you come back.
  final Set<String> again = {};

  // Lock now (manual lock): kept here so saving Bedtime doesn't change it.
  bool manual = false;
  String? manualUntil; // UTC ISO, null = until unlocked

  // Bedtime: every day From–To, or a Timer that starts now.
  bool bedOn = false;
  bool bedByTimer = false;
  TimeOfDay bedFrom = const TimeOfDay(hour: 21, minute: 0);
  TimeOfDay bedTo = const TimeOfDay(hour: 7, minute: 0);
  int bedMinutes = 1;
  DateTime? bedStart, bedEnd; // the running bedtime timer

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    sub = GoplayLock.events().listen((e) {
      if (e['type'] == 'state') setState(() => st = Map<String, dynamic>.from(e));
      if (e['type'] == 'permissions') refresh();
    });
    startPoll();
    restore().then((_) => refresh());
  }

  /// Check every 2 s, but only while this screen is on the phone (not in the background).
  void startPoll() {
    poll?.cancel();
    poll = Timer.periodic(const Duration(seconds: 2), (_) => refresh());
  }

  /// The app may have been closed while a lock or bedtime was on: read the saved policy back.
  Future<void> restore() async {
    try {
      final raw = (await GoplayLock.debugInfo())['policy'];
      if (raw is! String) return;
      final p = jsonDecode(raw) as Map<String, dynamic>;
      version = ((p['version'] as num?)?.toInt() ?? 0) + 1;
      final m = p['manualLock'];
      final bed = (p['schedules'] as List? ?? []).cast<Map>().where((s) => s['name'] == 'Bedtime').firstOrNull;
      if (!mounted) return;
      setState(() {
        manual = m != null;
        manualUntil = m?['until'] as String?;
        if (bed != null) {
          bedOn = true;
          final start = _time(bed['start'] as String), end = _time(bed['end'] as String);
          if ((bed['days'] as List).length == 7) {
            bedByTimer = false;
            bedFrom = start;
            bedTo = end;
          } else {
            bedByTimer = true; // a timer bedtime is saved for today only
            final now = DateTime.now();
            bedStart = DateTime(now.year, now.month, now.day, start.hour, start.minute);
            bedEnd = DateTime(now.year, now.month, now.day, end.hour, end.minute, int.parse((bed['end'] as String).split(':').elementAtOrNull(2) ?? '0'));
            if (bedEnd!.isBefore(bedStart!)) bedEnd = bedEnd!.add(const Duration(days: 1));
          }
        }
      });
    } catch (_) {}
  }

  TimeOfDay _time(String s) {
    final p = s.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    sub?.cancel();
    poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      startPoll();
      refresh(); // back from Settings → the row turns ✓ Done
      Future.delayed(const Duration(milliseconds: 800), refresh); // some switches land a moment later
    } else if (s == AppLifecycleState.paused) {
      poll?.cancel(); // nobody is looking: stop checking
      poll = null;
    }
  }

  Future<void> refresh() async {
    final p = await GoplayLock.status();
    final s = await GoplayLock.state();
    if (!mounted) return;
    if (!mapEquals(p, perms) || !mapEquals(s, st)) {
      // redraw only when something really changed
      setState(() {
        perms = p;
        st = s;
      });
    }
    // A finished timer (Lock now or Bedtime) switches itself off here too.
    final now = DateTime.now();
    if (manual && manualUntil != null && DateTime.parse(manualUntil!).isBefore(now)) {
      manual = false;
      manualUntil = null;
    }
    if (bedOn && bedByTimer && bedEnd != null && !bedEnd!.isAfter(now)) {
      setState(() {
        bedOn = false;
        bedStart = bedEnd = null;
      });
      await savePolicy();
    }
  }

  bool get locked => st['state'] == 'MANUAL';
  bool get bedtimeNow => st['state'] == 'SCHEDULE';
  bool get anyLock => locked || bedtimeNow;
  String hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  bool isDone(String k) => perms[k] == true && !again.contains(k);
  int get done => _perms.where((p) => isDone(p.key)).length;

  String timerLabel(int? m) => m == null ? 'Until unlocked' : (m == 1 ? '1 minute' : '$m minutes');

  /// Plays the server: the same JSON as GET /child/policy → data.
  Future<void> savePolicy() async {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    String clock(DateTime t) => '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
    final schedules = <Map<String, dynamic>>[
      if (bedOn && !bedByTimer)
        {'name': 'Bedtime', 'days': _days, 'start': '${hhmm(bedFrom)}:00', 'end': '${hhmm(bedTo)}:00', 'pausedToday': false},
      if (bedOn && bedByTimer && bedStart != null && bedEnd != null)
        {'name': 'Bedtime', 'days': [_days[bedStart!.weekday - 1]], 'start': clock(bedStart!), 'end': clock(bedEnd!), 'pausedToday': false},
    ];
    await GoplayLock.savePolicy(jsonEncode({
      'version': version++,
      'date': '${now.year}-${two(now.month)}-${two(now.day)}',
      'todayLimitMin': 1440, // this test checks Lock now and Bedtime only
      'missionsEarnTime': false,
      'maxEarnedPerDayMin': 0,
      'today': {'usedMin': 0, 'earnedMin': 0, 'bonusMin': 0},
      'schedules': schedules,
      'manualLock': manual ? {'until': manualUntil} : null,
      'parent': {'phone': '01000000000', 'kidsCallMe': 'Mum'},
      'child': {'name': 'Adam', 'character': 'k1'},
    }));
  }

  Future<void> lockNow() async {
    manual = true;
    manualUntil = minutes == null ? null : DateTime.now().add(Duration(minutes: minutes!)).toUtc().toIso8601String();
    await GoplayLock.start(deviceToken: 'test', apiUrl: '');
    await savePolicy();
    await GoplayLock.showLock(); // leave GoPlay → the lock screen goes up
  }

  /// Save Bedtime; if it is bedtime right now, the lock screen goes up at once.
  Future<void> applyBedtime() async {
    await GoplayLock.start(deviceToken: 'test', apiUrl: '');
    await savePolicy();
    await Future.delayed(const Duration(milliseconds: 400)); // the guard checks the new rules
    final s = await GoplayLock.state();
    if (s['state'] == 'SCHEDULE') await GoplayLock.showLock();
    await refresh();
  }

  Future<void> setBedtime(bool on) async {
    setState(() {
      bedOn = on;
      if (!on) bedStart = bedEnd = null;
    });
    if (on && bedByTimer) return; // the timer waits for "Start bedtime"
    await applyBedtime();
  }

  Future<void> startBedTimer() async {
    final now = DateTime.now();
    setState(() {
      bedStart = DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second);
      bedEnd = bedStart!.add(Duration(minutes: bedMinutes));
    });
    await applyBedtime();
  }

  Future<void> pickTime(bool from) async {
    final t = await showTimePicker(
      context: context,
      initialTime: from ? bedFrom : bedTo,
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (t == null) return;
    setState(() => from ? bedFrom = t : bedTo = t);
    if (bedOn) await applyBedtime();
  }

  /// Accessibility and device admin are really switched off. The other four can't be (Android rule),
  /// so they go back to Allow and must be tapped again.
  Future<void> resetPermissions() async {
    await GoplayLock.resetPermissions(); // also clears the saved policy
    manual = false;
    manualUntil = null;
    bedOn = false;
    bedStart = bedEnd = null;
    await refresh();
    setState(() => again
      ..clear()
      ..addAll(_perms.map((p) => p.key).where((k) => perms[k] == true)));
  }

  void allow(String k) {
    setState(() => again.remove(k));
    GoplayLock.openSettings(k);
  }

  Future<void> unlock() async {
    manual = false;
    manualUntil = null;
    await savePolicy();
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final left = _perms.length - done;
    return Scaffold(
      backgroundColor: const Color(0xFFFFFAF2),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 16), children: [
              const Center(child: Text('Protect this phone', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: navy))),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1C9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFFE08A)),
                ),
                child: const Text('👨‍👩‍👦  Parent: do this part with Adam. Tap each one — we show you exactly what to switch on.',
                    style: TextStyle(color: Color(0xFF8A6A1F), fontSize: 14, height: 1.35)),
              ),
              const SizedBox(height: 18),
              Row(children: [
                const Text('Permissions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
                const Spacer(),
                Text('$done of ${_perms.length}', style: const TextStyle(color: grey, fontSize: 13)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: done / _perms.length,
                  minHeight: 8,
                  color: green,
                  backgroundColor: const Color(0xFFE5E9EF),
                ),
              ),
              const SizedBox(height: 6),
              for (final p in _perms) _row(p),
              const SizedBox(height: 10),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFD64545)),
                  onPressed: anyLock ? null : resetPermissions,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset permissions', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Lock timer', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
              const SizedBox(height: 4),
              const Text('How long Lock now keeps the phone locked. When it ends, the phone opens by itself.',
                  style: TextStyle(fontSize: 13, color: grey)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in _timers) _chip(timerLabel(m), minutes == m, blue, locked ? null : () => setState(() => minutes = m)),
              ]),
              const SizedBox(height: 22),
              _bedtime(left),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: locked
                ? _bottom('🔓 Unlock', green, unlock)
                : bedtimeNow
                    ? _bottom('☀️ Stop bedtime', green, () => setBedtime(false))
                    : _bottom(left == 0 ? '🔒 Lock now · ${timerLabel(minutes)}' : 'Lock now · $left left', blue, left == 0 ? lockNow : null),
          ),
        ]),
      ),
    );
  }

  Future<void> setMode(bool timer) async {
    if (timer == bedByTimer) return;
    setState(() {
      bedByTimer = timer;
      bedStart = bedEnd = null;
    });
    await applyBedtime(); // From–To applies at once; Timer waits for "Start bedtime"
  }

  /// Bedtime: switch on, then every day From–To, or a Timer from now.
  Widget _bedtime(int left) {
    final ready = left == 0; // the lock needs all 6 permissions
    final running = bedOn && bedByTimer && bedEnd != null;
    String hm(DateTime t) => hhmm(TimeOfDay.fromDateTime(t));
    final sub = !bedOn
        ? 'Off'
        : bedByTimer
            ? (running ? 'Locked until ${hm(bedEnd!)}' : 'Pick how long, then start')
            : 'Every day ${hhmm(bedFrom)} – ${hhmm(bedTo)}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3E6F0)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Image.asset('assets/bedtime_icon.png', width: 40, height: 40, cacheWidth: 120), // decode small
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Bedtime', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 12, color: grey)),
            ]),
          ),
          Switch(value: bedOn, activeTrackColor: indigo, onChanged: ready || bedOn ? setBedtime : null),
        ]),
        if (!ready && !bedOn)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Allow all permissions first.', style: TextStyle(fontSize: 12, color: grey)),
          ),
        if (bedOn) ...[
          const SizedBox(height: 14),
          Row(children: [
            _chip('From – To', !bedByTimer, indigo, running ? null : () => setMode(false)),
            const SizedBox(width: 8),
            _chip('Timer', bedByTimer, indigo, () => setMode(true)),
          ]),
          const SizedBox(height: 14),
          if (!bedByTimer) ...[
            Row(children: [
              Expanded(child: _timeBox('From', bedFrom, () => pickTime(true))),
              const SizedBox(width: 10),
              Expanded(child: _timeBox('To', bedTo, () => pickTime(false))),
            ]),
            const SizedBox(height: 8),
            Text('The phone locks at ${hhmm(bedFrom)} and opens by itself at ${hhmm(bedTo)}.',
                style: const TextStyle(fontSize: 12, color: grey)),
          ] else ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final m in _bedTimers) _chip(timerLabel(m), bedMinutes == m, indigo, running ? null : () => setState(() => bedMinutes = m)),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: indigo,
                  disabledBackgroundColor: const Color(0xFFE8E7FF),
                  disabledForegroundColor: indigo,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: running ? null : startBedTimer,
                child: Text(running ? '🌙 Bedtime until ${hm(bedEnd!)}' : '🌙 Start bedtime · ${timerLabel(bedMinutes)}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
          ],
        ],
      ]),
    );
  }

  Widget _timeBox(String label, TimeOfDay t, VoidCallback onTap) => Material(
        color: const Color(0xFFF3F2FF),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 12, color: grey, fontWeight: FontWeight.w600)),
              Text(hhmm(t), style: const TextStyle(fontSize: 22, color: indigo, fontWeight: FontWeight.w900)),
            ]),
          ),
        ),
      );

  Widget _chip(String label, bool selected, Color color, VoidCallback? onTap) => ChoiceChip(
        label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? Colors.white : navy)),
        selected: selected,
        selectedColor: color,
        backgroundColor: Colors.white,
        disabledColor: selected ? color : Colors.white,
        showCheckmark: false,
        side: BorderSide(color: selected ? color : const Color(0xFFD5DBE3)),
        shape: const StadiumBorder(),
        onSelected: onTap == null ? null : (_) => onTap(),
      );

  Widget _bottom(String label, Color color, VoidCallback? onTap) => SizedBox(
        width: double.infinity,
        height: 56,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            disabledBackgroundColor: const Color(0xFFE3E7ED),
            disabledForegroundColor: const Color(0xFF9AA5B4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: onTap,
          child: Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        ),
      );

  Widget _row(_Perm p) {
    final done = isDone(p.key);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEDEFF3)))),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: p.tile, borderRadius: BorderRadius.circular(10)),
          child: Text(p.emoji, style: const TextStyle(fontSize: 20)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy)),
            const SizedBox(height: 2),
            Text(p.sub, style: const TextStyle(fontSize: 12, color: grey)),
          ]),
        ),
        if (done)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: const Color(0xFFDDF7EA), borderRadius: BorderRadius.circular(8)),
            child: const Text('✓ Done', style: TextStyle(color: Color(0xFF1E9E63), fontWeight: FontWeight.w800, fontSize: 13)),
          )
        else
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: blue, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(horizontal: 18)),
            onPressed: () => allow(p.key),
            child: const Text('Allow', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
      ]),
    );
  }
}
