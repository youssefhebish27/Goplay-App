// P-14 Child detail (tap a child on Home): the hero, age, interests and protection, the screen-time
// card, Child Mode, and Limits & schedules.
// P-15 Screen time: used today, Lock now / Unlock / Add time, daily limits, schedules and the last
// 7 days (the child's phone sends its minutes about once a minute).
// Part 1 build: no points, missions or Activity yet (they come with missions).
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../live.dart';
import '../fun.dart';
import '../lang.dart';
import '../setup.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'child_mode_screens.dart';
import 'connect_screen.dart';
import 'limits_screen.dart';
import 'settings_screens.dart';

/// A small sheet with a few choices (Lock now: 30 min / 1 hour / until I unlock; Add time: 15/30/60).
Future<T?> pickOne<T>(BuildContext context, String title, List<(String, T, String)> options) => showModalBottomSheet<T>(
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
          for (final (i, (label, value, emoji)) in options.indexed)
            PopIn(
              delay: 40 * i,
              rise: 8,
              child: Padding(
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
                    trailing: const Icon(Icons.chevron_right_rounded, color: grey),
                    onTap: () => Navigator.of(ctx).pop(value),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  ),
);

/// Lock now → sheet → POST lock. Returns the new state from the server, or null when nothing changed.
Future<ScreenTime?> lockFlow(BuildContext context, Child c) async {
  final first = c.name.split(' ').first;
  final minutes = await pickOne<int>(context, tr("Lock $first's phone", 'اقفل تليفون $first'), [
    (tr('For 30 minutes', 'لمدة 30 دقيقة'), 30, '⏱️'),
    (tr('For 1 hour', 'لمدة ساعة'), 60, '⏳'),
    (tr('Until I unlock it', 'لحد ما أفتحه أنا'), -1, '🔒'),
  ]);
  if (minutes == null || !context.mounted) return null;
  return _run(
    context,
    c.id,
    () => Api.lock(c.id, minutes == -1 ? null : minutes),
    (_) => tr("$first's phone is locked 🔒", 'تليفون $first اتقفل 🔒'),
  );
}

/// The phone is locked for Bedtime (or another schedule): the parent can open it for a while, or until the end.
/// After that the schedule locks it again by itself.
Future<ScreenTime?> openFlow(BuildContext context, Child c, ScreenTime t) async {
  final first = c.name.split(' ').first;
  final name = known(t.scheduleName ?? tr('Quiet time', 'وقت راحة'));
  final end = t.scheduleEnd == null ? '' : ' (${clockTime(t.scheduleEnd!)})';
  final minutes = await pickOne<int>(context, tr("Open $first's phone during $name", 'افتح تليفون $first في $name'), [
    (tr('For 15 minutes', 'لمدة 15 دقيقة'), 15, '🌱'),
    (tr('For 30 minutes', 'لمدة 30 دقيقة'), 30, '⏱️'),
    (tr('For 1 hour', 'لمدة ساعة'), 60, '⏳'),
    (tr('Until $name ends$end', 'لحد ما $name يخلص$end'), -1, '🔓'),
  ]);
  if (minutes == null || !context.mounted) return null;
  return _run(context, c.id, () => Api.open(c.id, minutes == -1 ? null : minutes), (now) {
    if (now.openUntil == null) return tr("$first's phone is open 🔓", 'تليفون $first اتفتح 🔓');
    final at = timeOf(now.openUntil!);
    return tr("$first's phone is open until $at 🔓", 'تليفون $first مفتوح لحد $at 🔓');
  });
}

/// Opened during Bedtime, and the parent locks it again: Bedtime is simply back, so there is nothing to choose.
Future<ScreenTime?> lockAgainFlow(BuildContext context, Child c, ScreenTime t) {
  final name = known(t.scheduleName ?? tr('Quiet time', 'وقت راحة'));
  return _run(context, c.id, () => Api.lock(c.id, null), (_) => tr('Locked again: $name is back on 🔒', 'اتقفل تاني: $name رجع 🔒'));
}

/// Ends "Lock now". Bedtime or a used-up day can still keep the phone locked: then say so, or offer to open it.
Future<ScreenTime?> unlockFlow(BuildContext context, Child c) async {
  final first = c.name.split(' ').first;
  final now = await _run(
    context,
    c.id,
    () => Api.unlock(c.id),
    (now) => switch (now.lockState) {
      'SCHEDULE' => null,
      'TIME_UP' => tr("Your lock is off, but today's time is used up", 'قفلك اتشال، بس وقت النهارده خلص'),
      _ => tr("$first's phone is open 🔓", 'تليفون $first اتفتح 🔓'),
    },
  );
  if (now?.lockState != 'SCHEDULE' || !context.mounted) return now;
  return await openFlow(context, c, now!) ?? now;
}

Future<ScreenTime?> addTimeFlow(BuildContext context, Child c) async {
  final first = c.name.split(' ').first;
  final minutes = await pickOne<int>(context, tr('Add time for $first today', 'زوّد وقت لـ $first النهارده'), [
    (tr('+15 minutes', '+15 دقيقة'), 15, '🌱'),
    (tr('+30 minutes', '+30 دقيقة'), 30, '🌿'),
    (tr('+1 hour', '+ساعة'), 60, '🌳'),
  ]);
  if (minutes == null || !context.mounted) return null;
  return _run(
    context,
    c.id,
    () => Api.addTime(c.id, minutes),
    (_) => tr('$first got ${hm(minutes)} more ✓', '$first خد ${hm(minutes)} زيادة ✓'),
  );
}

Future<ScreenTime?> _run(
  BuildContext context,
  String childId,
  Future<ScreenTime> Function() action,
  String? Function(ScreenTime now) done, // what to say, or null for nothing
) async {
  try {
    final now = await action();
    HapticFeedback.lightImpact();
    final text = done(now);
    if (text != null && context.mounted) toast(context, text, above: 16);
    return now;
  } on ApiError catch (e) {
    if (context.mounted) toast(context, e.friendly, error: true, above: 16);
    if (e.code != 'ALREADY_LOCKED' && e.code != 'NOT_LOCKED') return null;
    // the page was old (Bedtime started or ended a moment ago): show the state as it is now
    try {
      return await Api.screenTime(childId);
    } on ApiError {
      return null;
    }
  }
}

// ───────────────────────────── P-14 Child detail ─────────────────────────────

class ChildDetailScreen extends StatefulWidget {
  final Child child;
  final String callMe;
  final ScreenTime? time; // what Home already knows: the page opens filled, then reads again
  const ChildDetailScreen(this.child, {super.key, required this.callMe, this.time});

  @override
  State<ChildDetailScreen> createState() => _ChildDetailScreenState();
}

class _ChildDetailScreenState extends State<ChildDetailScreen> with LiveReload {
  late ScreenTime? time = widget.time;
  late Device? device = time?.device;
  late bool loaded = time != null;
  bool childMode = false;

  late Child c = widget.child; // read again on each load: the child may pick a new hero on the phone
  String get first => c.name.split(' ').first;

  @override
  void initState() {
    super.initState();
    _load();
    listenLive(_load, childId: widget.child.id);
  }

  Future<void> _load() async {
    try {
      final mode = await ChildModeStore.uses(c.id); // on this phone: no waiting
      final now = await Api.screenTime(c.id);
      if (!mounted) return;
      setState(() {
        c = now.child ?? c;
        device = now.device;
        time = now;
        reloadAt([now.changesAt], _load);
        childMode = mode;
        loaded = true;
      });
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
    }
  }

  void _startChildMode() => goTo(
    context,
    childModeStart(ChildModeKid(childId: c.id, name: c.name, character: c.character, callMe: widget.callMe)),
  );

  @override
  Widget build(BuildContext context) {
    final t = time, d = device;
    final age = ageGroups[c.ageGroup] ?? '';
    final (chip, chipColor, chipBg) = d == null
        ? (tr('📵 No phone yet', '📵 مفيش تليفون'), grey, const Color(0xFFEFF2F6))
        : d.protectionOk
        ? (tr("✓ Protected · $first's phone", '✓ محمي · تليفون $first'), green, greenBg)
        : (tr('⚠️ Protection is off', '⚠️ الحماية مقفولة'), red, const Color(0xFFFFE9E6));
    final status = t == null
        ? ''
        : switch (t.lockState) {
            'MANUAL' => tr('locked by you', 'إنت قفلته'),
            'TIME_UP' => tr("time's up", 'الوقت خلص'),
            'SCHEDULE' => known(t.scheduleName ?? tr('quiet time', 'وقت راحة')),
            'NO_PHONE' => tr('no phone', 'مفيش تليفون'),
            _ when t.openUntil != null => tr('open until ${timeOf(t.openUntil!)}', 'مفتوح لحد ${timeOf(t.openUntil!)}'),
            _ => tr('open', 'مفتوح'),
          };
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(
                c.name,
                onBack: () => Navigator.of(context).pop(),
                end: IconButton(
                  tooltip: tr('Manage $first', 'إدارة $first'),
                  icon: const Icon(Icons.settings_outlined, color: navy, size: 26),
                  onPressed: () async {
                    final gone = await Navigator.of(context)
                        .push<bool>(fadeRoute(ManageChildScreen(c, device: device)));
                    if (!context.mounted) return;
                    if (gone == true) {
                      Navigator.of(context).pop(); // the child was removed → Home
                    } else {
                      _load();
                    }
                  },
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      // header: hero, name · age, interests, protection
                      PopIn(
                        child: Row(
                          children: [
                            Hero(tag: 'hero-${c.id}', child: HeroAvatar(c.character, radius: 44)),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    age.isEmpty ? c.name : '${c.name} · $age',
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 2,
                                    children: [
                                      for (final k in c.interests)
                                        if (interests[k] != null)
                                          Text(
                                            '${interests[k]!.$1} ${Lang.ar ? interests[k]!.$3 : interests[k]!.$2}',
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              color: grey,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Chip2(chip, color: chipColor, background: chipBg, small: true),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (c.character == null) ...[
                        const SizedBox(height: 12),
                        Chip2(
                          tr('Waiting for $first to pick a hero', 'مستنيين $first يختار بطله'),
                          color: const Color(0xFF4A3A99),
                          background: const Color(0xFFF1ECFF),
                        ),
                      ],
                      const SizedBox(height: 16),
                      // the 3 stats come with missions and points (Part 2)
                      PopIn(
                        delay: 40,
                        child: Row(
                          children: [
                            Expanded(child: _SoonStat('⭐', tr('points', 'نقطة'))),
                            const SizedBox(width: 10),
                            Expanded(child: _SoonStat('✅', tr('missions this week', 'مهمة الأسبوع ده'))),
                            const SizedBox(width: 10),
                            Expanded(child: _SoonStat('🔓', tr('min earned today', 'دقيقة كسبها النهارده'))),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (!loaded)
                        const Padding(
                          padding: EdgeInsets.all(30),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else ...[
                        PopIn(
                          delay: 80,
                          child: _RowCard(
                            emoji: '📱',
                            title: tr('Screen time', 'وقت الشاشة'),
                            sub: t == null || t.lockState == 'NO_PHONE'
                                ? tr("Connect $first's phone to see it", 'اربط تليفون $first عشان تشوفه')
                                : tr(
                                    '${hm(t.usedMin)} of ${hm(t.allowedMin)} today · $status',
                                    '${hm(t.usedMin)} من ${hm(t.allowedMin)} النهارده · $status',
                                  ),
                            onTap: () =>
                                Navigator.of(context)
                                    .push(fadeRoute<void>(ScreenTimeScreen(c, protectionOk: d?.protectionOk, time: t)))
                                    .then((_) => _load()),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Active mission (Part 2)
                        PopIn(
                          delay: 120,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF6DB),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: const Color(0xFFFFE29A), width: 1.5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        tr('Active mission', 'المهمة الحالية'),
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
                                      ),
                                    ),
                                    const _Soon(),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Text('🧱', style: TextStyle(fontSize: 30)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        tr(
                                          'Give $first fun real-life missions. Each one earns points and extra time.',
                                          'إدّي $first مهام حلوة في الحقيقة. كل مهمة بتكسّبه نقط ووقت زيادة.',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: amberText,
                                          fontWeight: FontWeight.w600,
                                          height: 1.3,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PopIn(
                          delay: 160,
                          child: Row(
                            children: [
                              Expanded(
                                child: _HalfButton(
                                  tr('Give a mission', 'إدّي مهمة'),
                                  soon: true,
                                  onTap: () => toast(
                                    context,
                                    tr('Missions come in the next update 🎯', 'المهام جاية في التحديث الجاي 🎯'),
                                    info: true,
                                    above: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: d == null && !childMode
                                    ? _HalfButton(
                                        tr('Connect phone', 'اربط التليفون'),
                                        filled: true,
                                        onTap: () => goTo(context, ConnectScreen(c, fromHome: true)),
                                      )
                                    : _HalfButton(tr('Child Mode', 'وضع الطفل'), onTap: _startChildMode),
                              ),
                            ],
                          ),
                        ),
                        if (d == null && childMode) ...[
                          const SizedBox(height: 12),
                          PopIn(
                            delay: 180,
                            child: _RowCard(
                              emoji: '📱',
                              title: tr('$first got a phone?', '$first جاب موبايل؟'),
                              sub: tr(
                                'Connect it. The hero and settings move there.',
                                'اربطه. البطل والإعدادات هتتنقل عليه.',
                              ),
                              onTap: () => goTo(context, ConnectScreen(c, fromHome: true)),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        PopIn(
                          delay: 200,
                          child: _RowCard(
                            emoji: '📊',
                            title: tr('Activity', 'النشاط'),
                            sub: tr('Missions, rewards and points — one list', 'المهام والمكافآت والنقط في لستة واحدة'),
                            badge: const _Soon(),
                            onTap: () => toast(
                              context,
                              tr('Activity comes with missions and points.', 'النشاط جاي مع المهام والنقط.'),
                              info: true,
                              above: 16,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        PopIn(
                          delay: 240,
                          child: _RowCard(
                            emoji: '⏳',
                            title: tr('Limits & schedules', 'الحدود والمواعيد'),
                            sub: t == null
                                ? ''
                                : [
                                    t.schoolDayLimitMin == t.weekendLimitMin
                                        ? tr('${hm(t.schoolDayLimitMin)} a day', '${hm(t.schoolDayLimitMin)} في اليوم')
                                        : tr(
                                            '${hm(t.schoolDayLimitMin)} school days',
                                            '${hm(t.schoolDayLimitMin)} أيام الدراسة',
                                          ),
                                    ...t.schedules.map(known),
                                  ].join(' · '),
                            onTap: () =>
                                Navigator.of(context).push(fadeRoute<void>(LimitsScreen(c))).then((_) => _load()),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A white row: emoji tile, title, sub text, chevron.
class _RowCard extends StatelessWidget {
  final String emoji, title, sub;
  final VoidCallback? onTap;
  final Widget? badge;
  const _RowCard({required this.emoji, required this.title, required this.sub, this.onTap, this.badge});

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x0D0B1B3F), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFFEFF4FB), borderRadius: BorderRadius.circular(15)),
            child: Text(emoji, style: const TextStyle(fontSize: 24)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: navy),
                ),
                if (sub.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(fontSize: 13.5, color: grey, fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
          if (badge != null)
            badge!
          else if (onTap != null)
            const Icon(Icons.chevron_right_rounded, color: grey, size: 26),
        ],
      ),
    ),
  );
}

// ───────────────────────────── P-17 (small) Daily limits ─────────────────────────────

/// The daily-limit sheet: school days and weekend (30 min – 8 h, 15-minute steps). True when saved.
Future<bool> editLimits(BuildContext context, Child c, ScreenTime t) async {
  var school = t.schoolDayLimitMin.toDouble(), weekend = t.weekendLimitMin.toDouble();
  var different = t.schoolDayLimitMin != t.weekendLimitMin;
  var busy = false;
  final first = c.name.split(' ').first;
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        Widget slider(String label, double v, ValueChanged<double> on) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    hm(v.round()),
                    style: const TextStyle(fontWeight: FontWeight.w900, color: amberText, fontSize: 15),
                  ),
                ),
              ],
            ),
            Slider(
              value: v,
              min: 30,
              max: 480,
              divisions: 30,
              onChanged: (x) {
                HapticFeedback.selectionClick();
                on(x);
              },
            ),
          ],
        );
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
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
                  tr("$first's daily limit", 'الحد اليومي لـ $first'),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('When the time is used up, the phone locks by itself.', 'لما الوقت يخلص، التليفون بيتقفل لوحده.'),
                  style: const TextStyle(fontSize: 14, color: grey),
                ),
                const SizedBox(height: 14),
                slider(
                  different ? tr('School days', 'أيام الدراسة') : tr('Every day', 'كل يوم'),
                  school,
                  (x) => set(() => school = x),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: different,
                  onChanged: (v) => set(() {
                    different = v;
                    if (!v) weekend = school;
                  }),
                  title: Text(
                    tr('Different limit on weekends', 'حد مختلف في الويك إند'),
                    style: const TextStyle(fontWeight: FontWeight.w800, color: navy),
                  ),
                ),
                if (different)
                  slider(tr('Weekend (Fri, Sat)', 'الويك إند (جمعة وسبت)'), weekend, (x) => set(() => weekend = x)),
                const SizedBox(height: 10),
                BigButton(
                  tr('Save', 'احفظ'),
                  busy: busy,
                  onTap: () async {
                    set(() => busy = true);
                    try {
                      final s = school.round();
                      await Api.saveRules(c.id, s, different ? weekend.round() : s);
                      if (ctx.mounted) Navigator.of(ctx).pop(true);
                    } on ApiError catch (e) {
                      set(() => busy = false);
                      if (ctx.mounted) toast(ctx, e.friendly, error: true, above: 16);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (saved == true && context.mounted) {
    HapticFeedback.lightImpact();
    toast(
      context,
      tr("Saved. $first's phone gets it in a few seconds ✓", 'اتحفظ. تليفون $first هياخده في ثواني ✓'),
      above: 16,
    );
  }
  return saved == true;
}

// ───────────────────────────── P-15 Screen time ─────────────────────────────

class ScreenTimeScreen extends StatefulWidget {
  final Child child;
  final bool? protectionOk;
  final ScreenTime? time; // already known by the page before: shown at once
  const ScreenTimeScreen(this.child, {super.key, this.protectionOk, this.time});

  @override
  State<ScreenTimeScreen> createState() => _ScreenTimeScreenState();
}

class _ScreenTimeScreenState extends State<ScreenTimeScreen> with LiveReload {
  late ScreenTime? t = widget.time;
  UsageWeek? week;
  bool busy = false, weekApps = false; // Top apps: today or this week

  Child get c => widget.child;
  String get first => c.name.split(' ').first;

  @override
  void initState() {
    super.initState();
    _load();
    listenLive(_load, childId: widget.child.id);
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Api.screenTime(c.id), Api.usageWeek(c.id)]);
      if (!mounted) return;
      setState(() {
        t = r[0] as ScreenTime;
        week = r[1] as UsageWeek;
        reloadAt([t!.changesAt], _load);
      });
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
    }
  }

  Future<void> _act(Future<ScreenTime?> Function() f) async {
    setState(() => busy = true);
    final now = await f(); // the answer is the new state: shown at once
    if (!mounted) return;
    setState(() {
      t = now ?? t;
      busy = false;
    });
    if (now != null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = this.t;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(tr("$first's screen time", 'وقت شاشة $first'), onBack: () => Navigator.of(context).pop()),
              Expanded(
                child: t == null
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          children: [
                            PopIn(child: _usedCard(t)),
                            const SizedBox(height: 14),
                            PopIn(delay: 60, child: _mainButton(t)),
                            const SizedBox(height: 14),
                            PopIn(
                              delay: 120,
                              child: _RowCard(
                                emoji: '⏳',
                                title: tr('Daily limits', 'الحد اليومي'),
                                sub: t.schoolDayLimitMin == t.weekendLimitMin
                                    ? tr('${hm(t.schoolDayLimitMin)} every day', '${hm(t.schoolDayLimitMin)} كل يوم')
                                    : tr(
                                        '${hm(t.schoolDayLimitMin)} school days · ${hm(t.weekendLimitMin)} weekend',
                                        '${hm(t.schoolDayLimitMin)} أيام الدراسة · ${hm(t.weekendLimitMin)} الويك إند',
                                      ),
                                onTap: () async {
                                  if (await editLimits(context, c, t)) _load();
                                },
                              ),
                            ),
                            // Schedules live in "Limits & schedules" on the child's page: this page is about time used
                            const SizedBox(height: 18),
                            if (week != null) ...[
                              PopIn(delay: 220, child: _topApps(week!)),
                              const SizedBox(height: 14),
                              PopIn(
                                delay: 260,
                                child: _WeekChart(_days(week!, t), t.schoolDayLimitMin, t.weekendLimitMin),
                              ),
                            ],
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _usedCard(ScreenTime t) {
    final ok = widget.protectionOk;
    final open = t.lockState == 'OPEN';
    final running = open && t.inUse;
    final until = t.openUntil; // opened during Bedtime
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [BoxShadow(color: Color(0x0D0B1B3F), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: LiveUsage(
        usedMin: t.usedMin,
        allowedMin: t.allowedMin,
        running: running,
        builder: (context, used, left) {
          final share = t.allowedMin == 0 ? 0.0 : (used / (t.allowedMin * 60)).clamp(0.0, 1.0);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      switch (t.lockState) {
                        'OPEN' when until != null => tr('Open until', 'مفتوح لحد'),
                        'OPEN' => tr('Time left today', 'الوقت الفاضل النهارده'),
                        'SCHEDULE' when t.scheduleEnd != null => tr(
                          '🌙 ${known(t.scheduleName!)} · opens at',
                          '🌙 ${known(t.scheduleName!)} · هيفتح',
                        ),
                        _ => tr('Used today', 'اتستخدم النهارده'),
                      },
                      style: const TextStyle(fontSize: 14.5, color: grey, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (ok != null)
                    Chip2(
                      ok ? tr('✓ Protected', '✓ محمي') : tr('⚠️ Protection off', '⚠️ الحماية مقفولة'),
                      color: ok ? green : red,
                      background: ok ? greenBg : const Color(0xFFFFE9E6),
                      small: true,
                    ),
                ],
              ),
              const SizedBox(height: 2),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Text(
                  switch (t.lockState) {
                    'OPEN' when until != null => timeOf(until),
                    'OPEN' => clock(left, seconds: running),
                    'SCHEDULE' when t.scheduleEnd != null => clockTime(t.scheduleEnd!),
                    _ => clock(used),
                  },
                  key: ValueKey((t.lockState, until)),
                  style: const TextStyle(
                    fontSize: 38,
                    fontWeight: FontWeight.w900,
                    color: navy,
                    fontFeatures: [FontFeature.tabularFigures()], // the digits don't jump while counting
                  ),
                ),
              ),
              if (running) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    const _LiveDot(),
                    const SizedBox(width: 7),
                    Text(
                      tr('$first is on the phone now', '$first ماسك التليفون دلوقتي'),
                      style: const TextStyle(fontSize: 13.5, color: green, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              TweenAnimationBuilder<double>(
                tween: Tween(end: share),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 12,
                    backgroundColor: const Color(0xFFE9EEF5),
                    color: t.lockState == 'TIME_UP' ? red : (share > 0.85 ? const Color(0xFFF59E0B) : blue),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t.extraMin > 0
                    ? tr(
                        'Used ${clock(used)} of ${hm(t.allowedMin)} · +${hm(t.extraMin)} added today',
                        'استخدم ${clock(used)} من ${hm(t.allowedMin)} · +${hm(t.extraMin)} زيادة النهارده',
                      )
                    : tr(
                        'Used ${clock(used)} of ${hm(t.allowedMin)} today',
                        'استخدم ${clock(used)} من ${hm(t.allowedMin)} النهارده',
                      ),
                style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w600),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The 7 days, with today's bar = "Used today" (it moves live; the stored day can be 30 s behind).
  static List<(DateTime, int)> _days(UsageWeek w, ScreenTime t) => [
    for (final (i, (d, m)) in w.days.indexed) (d, i == w.days.length - 1 && t.usedMin > m ? t.usedMin : m),
  ];

  /// Top 5 apps (today / this week) and "Other apps" for the rest, so the list adds up to the total.
  /// Both come from the lock's own count on the phone, the same minutes as "Used today".
  Widget _topApps(UsageWeek w) {
    final total = weekApps ? _days(w, t!).fold<int>(0, (s, d) => s + d.$2) : t!.usedMin;
    final top = weekApps ? w.week : w.today;
    final other = total - top.fold<int>(0, (s, a) => s + a.min);
    final list = [...top, if (top.isNotEmpty && other > 0) AppUse.other(tr('Other apps', 'أبلكيشنز تانية'), other)];
    final most = list.fold<int>(1, (m, a) => a.min > m ? a.min : m);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Where the time went', 'الوقت راح فين'),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: navy),
                    ),
                    Text(
                      tr('${hm(total)} in total', '${hm(total)} في المجموع'),
                      style: const TextStyle(fontSize: 13, color: grey, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              _Toggle(
                left: tr('Today', 'النهارده'),
                right: tr('7 days', '7 أيام'),
                isRight: weekApps,
                onChanged: (v) => setState(() => weekApps = v),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                t?.lockState == 'NO_PHONE'
                    ? tr("Connect $first's phone to see the apps.", 'اربط تليفون $first عشان تشوف الأبلكيشنز.')
                    : tr(
                        'No apps used yet ${weekApps ? 'this week' : 'today'}.',
                        'مفيش أبلكيشنز اتفتحت ${weekApps ? 'الأسبوع ده' : 'النهارده'} لسه.',
                      ),
                style: const TextStyle(fontSize: 14, color: grey),
              ),
            )
          else
            for (final (i, a) in list.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              _AppRow(a, share: a.min / most),
            ],
        ],
      ),
    );
  }

  /// One big button by state: Lock now (purple) · Unlock · Add time · already locked by a schedule.
  Widget _mainButton(ScreenTime t) {
    final (label, color, Future<ScreenTime?> Function() f) = switch (t.lockState) {
      'MANUAL' => (tr('🔓 Unlock $first\'s phone', '🔓 افتح تليفون $first'), green, () => unlockFlow(context, c)),
      'TIME_UP' => (tr('+ Add time for $first', '+ زوّد وقت لـ $first'), blue, () => addTimeFlow(context, c)),
      'SCHEDULE' => (tr('🔓 Unlock $first\'s phone', '🔓 افتح تليفون $first'), green, () => openFlow(context, c, t)),
      'NO_PHONE' => (tr("Connect $first's phone first", 'اربط تليفون $first الأول'), grey, () async => null),
      _ => (
        tr("🔒 Lock $first's phone now", '🔒 اقفل تليفون $first دلوقتي'),
        purple,
        () => t.openUntil == null ? lockFlow(context, c) : lockAgainFlow(context, c, t),
      ),
    };
    return SizedBox(
      height: 60,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        onPressed: busy || t.lockState == 'NO_PHONE' ? null : () => _act(f),
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
              )
            : Text(label, style: const TextStyle(fontSize: 17.5, fontWeight: FontWeight.w900)),
      ),
    );
  }
}

/// Last 7 days: one bar a day, today in full blue, the average on top.
/// A day that went over its limit (school day or weekend: Friday and Saturday) is orange.
class _WeekChart extends StatelessWidget {
  final List<(DateTime, int)> days;
  final int schoolLimit, weekendLimit;
  const _WeekChart(this.days, this.schoolLimit, this.weekendLimit);

  int get avg => days.isEmpty ? 0 : (days.fold<int>(0, (s, d) => s + d.$2) / days.length).round();
  int limitOf(DateTime d) =>
      d.weekday == DateTime.friday || d.weekday == DateTime.saturday ? weekendLimit : schoolLimit;
  bool over((DateTime, int) d) => d.$2 > limitOf(d.$1);

  static const _en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _ar = ['اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت', 'حد'];

  @override
  Widget build(BuildContext context) {
    final top = days.fold<int>(60, (m, d) => d.$2 > m ? d.$2 : m);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Last 7 days', 'آخر 7 أيام'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: navy),
                ),
              ),
              Text(
                tr('avg ${hm(avg)}', 'المتوسط ${hm(avg)}'),
                style: const TextStyle(fontSize: 13.5, color: grey, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, (date, min)) in days.indexed)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (min > 0)
                            Text(
                              hm(min),
                              maxLines: 1,
                              style: const TextStyle(fontSize: 10, color: grey, fontWeight: FontWeight.w700),
                            ),
                          const SizedBox(height: 3),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: min / top),
                            duration: Duration(milliseconds: 600 + 70 * i),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, _) => Container(
                              height: 6 + 100 * v,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                gradient: over(days[i])
                                    ? const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [Color(0xFFFFB547), Color(0xFFF59E0B)],
                                      )
                                    : i == days.length - 1
                                    ? const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [Color(0xFF22C59A), Color(0xFF1E88E5)],
                                      )
                                    : null,
                                color: over(days[i]) || i == days.length - 1 ? null : const Color(0xFFD5E6F7),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            (Lang.ar ? _ar : _en)[date.weekday - 1],
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: i == days.length - 1 ? navy : grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (days.any(over)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(4)),
                ),
                const SizedBox(width: 6),
                Text(
                  tr('Went over the daily limit', 'عدّى الحد اليومي'),
                  style: const TextStyle(fontSize: 12.5, color: grey, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The small purple "Coming soon" label on things that come with missions (Part 2).
class _Soon extends StatelessWidget {
  const _Soon();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(color: const Color(0xFFF1ECFF), borderRadius: BorderRadius.circular(10)),
    child: Text(
      tr('Coming soon', 'قريبًا'),
      style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFF5B45D9)),
    ),
  );
}

/// One of the 3 stats (points · missions · minutes earned), waiting for missions.
class _SoonStat extends StatelessWidget {
  final String emoji, label;
  const _SoonStat(this.emoji, this.label);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
    child: Column(
      children: [
        Text(
          '$emoji —',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: const TextStyle(fontSize: 11.5, color: grey, fontWeight: FontWeight.w700, height: 1.2),
        ),
        const SizedBox(height: 6),
        const _Soon(),
      ],
    ),
  );
}

/// Half-width button: Give a mission (soon) · Child Mode · Connect phone.
class _HalfButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool soon, filled;
  const _HalfButton(this.label, {required this.onTap, this.soon = false, this.filled = false});

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: soon ? const Color(0xFFE9EDF3) : (filled ? blue : Colors.white),
        borderRadius: BorderRadius.circular(18),
        border: soon || filled ? null : Border.all(color: line, width: 1.5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w900,
          color: soon ? grey : (filled ? Colors.white : navy),
        ),
      ),
    ),
  );
}

/// A green dot that breathes: "on the phone now".
class _LiveDot extends StatefulWidget {
  const _LiveDot();
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(begin: 0.35, end: 1.0).animate(c),
    child: Container(
      width: 9,
      height: 9,
      decoration: const BoxDecoration(color: green, shape: BoxShape.circle),
    ),
  );
}

/// Two small choices side by side (Today | 7 days).
class _Toggle extends StatelessWidget {
  final String left, right;
  final bool isRight;
  final ValueChanged<bool> onChanged;
  const _Toggle({required this.left, required this.right, required this.isRight, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget part(String text, bool on, bool value) => GestureDetector(
      onTap: () => onChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: on ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: on ? const [BoxShadow(color: Color(0x140B1B3F), blurRadius: 6, offset: Offset(0, 2))] : null,
        ),
        child: Text(
          text,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: on ? navy : grey),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0xFFEFF2F6), borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [part(left, !isRight, false), part(right, isRight, true)]),
    );
  }
}

/// One app: icon, name, a bar, the time.
class _AppRow extends StatelessWidget {
  final AppUse app;
  final double share;
  const _AppRow(this.app, {required this.share});

  @override
  Widget build(BuildContext context) {
    final icon = app.icon;
    final letterColor = Colors.primaries[app.pkg.hashCode.abs() % Colors.primaries.length];
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 36,
            height: 36,
            child: icon != null
                ? Image.memory(icon, fit: BoxFit.cover, gaplessPlayback: true)
                : ColoredBox(
                    color: letterColor.withValues(alpha: 0.15),
                    child: Center(
                      child: Text(
                        app.pkg == AppUse.otherKey ? '⋯' : app.name.characters.first.toUpperCase(),
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: letterColor),
                      ),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      app.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: navy),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    hm(app.min),
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: grey),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: share.clamp(0.04, 1.0)),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: v,
                    minHeight: 6,
                    backgroundColor: const Color(0xFFEFF2F6),
                    color: blue,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
