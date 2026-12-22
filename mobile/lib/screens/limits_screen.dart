// P-17 Limits & schedules: the daily limits and the quiet times (Bedtime, School, Homework…).
// A schedule locks the child's phone from start to end on its days (Cairo time); it can cross
// midnight (21:00–07:00). Each one has an on/off switch; tap it to change it.
// The child gets a warning 5 and 1 minutes before it starts (C-04b).
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../live.dart';
import '../fun.dart';
import '../lang.dart';
import '../theme.dart';
import 'child_detail_screen.dart';

const _days = ['SAT', 'SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI'];
const _dayEn = {'SAT': 'Sat', 'SUN': 'Sun', 'MON': 'Mon', 'TUE': 'Tue', 'WED': 'Wed', 'THU': 'Thu', 'FRI': 'Fri'};
const _dayAr = {'SAT': 'سبت', 'SUN': 'حد', 'MON': 'اتنين', 'TUE': 'تلات', 'WED': 'أربع', 'THU': 'خميس', 'FRI': 'جمعة'};
const _schoolDays = ['SUN', 'MON', 'TUE', 'WED', 'THU'];

/// "Every day" / "Sun–Thu" / "Sat, Mon"
String daysText(List<String> d) {
  if (d.length == 7) return tr('Every day', 'كل يوم');
  if (d.length == 5 && _schoolDays.every(d.contains)) return tr('Sun–Thu', 'حد–خميس');
  if (d.length == 2 && d.contains('FRI') && d.contains('SAT')) return tr('Weekend', 'الويك إند');
  return [
    for (final x in _days)
      if (d.contains(x)) (Lang.ar ? _dayAr : _dayEn)[x]!,
  ].join(', ');
}

/// Ready-made schedules, so most parents just tap one.
List<Schedule> _templates() => [
  Schedule(name: tr('Bedtime', 'وقت النوم'), icon: '🌙', days: [..._days], start: '21:00', end: '07:00'),
  Schedule(name: tr('School', 'المدرسة'), icon: '🎒', days: [..._schoolDays], start: '08:00', end: '14:00'),
  Schedule(name: tr('Homework', 'المذاكرة'), icon: '📚', days: [..._schoolDays], start: '17:00', end: '18:00'),
  Schedule(name: tr('Family time', 'وقت العيلة'), icon: '🍽️', days: [..._days], start: '19:00', end: '20:00'),
];

/// How long a schedule keeps the phone locked, in minutes. It can cross midnight (21:00–07:00 = 600).
int lockedMinutes(String start, String end) {
  int min(String t) => int.parse(t.split(':')[0]) * 60 + int.parse(t.split(':')[1]);
  return (min(end) - min(start) + 24 * 60) % (24 * 60);
}

/// Longer than this is probably 1 PM picked instead of 1 AM: ask before saving.
const _longLock = 12 * 60;

class LimitsScreen extends StatefulWidget {
  final Child child;
  const LimitsScreen(this.child, {super.key});

  @override
  State<LimitsScreen> createState() => _LimitsScreenState();
}

class _LimitsScreenState extends State<LimitsScreen> with LiveReload {
  ScreenTime? t;
  List<Schedule>? list;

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
      final r = await Future.wait([Api.screenTime(c.id), Api.schedules(c.id)]);
      if (!mounted) return;
      setState(() {
        t = r[0] as ScreenTime;
        list = r[1] as List<Schedule>;
      });
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 16);
    }
  }

  Future<void> _toggle(Schedule s, bool on) async {
    HapticFeedback.selectionClick();
    setState(() => s.enabled = on);
    try {
      await Api.updateSchedule(c.id, s.id!, {'enabled': on});
      if (mounted) {
        toast(
          context,
          on
              ? tr('${known(s.name)} is on ✓', '${known(s.name)} اتشغّل ✓')
              : tr('${known(s.name)} is off', '${known(s.name)} اتقفل'),
          above: 16,
        );
      }
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => s.enabled = !on);
        toast(context, e.friendly, error: true, above: 16);
      }
    }
  }

  /// New: pick a ready-made one (or Custom) → the editor. Existing: the editor.
  Future<void> _edit([Schedule? s]) async {
    var x = s;
    if (x == null) {
      final pick = await pickOne<int>(context, tr('Add a schedule', 'ضيف ميعاد'), [
        for (final (i, tpl) in _templates().indexed)
          ('${tpl.name} · ${clockTime(tpl.start)} – ${clockTime(tpl.end)}', i, tpl.icon),
        (tr('Custom', 'ميعاد تاني'), -1, '✏️'),
      ]);
      if (pick == null || !mounted) return;
      x = pick == -1
          ? Schedule(name: '', icon: '⏰', days: [..._days], start: '16:00', end: '17:00')
          : _templates()[pick];
    }
    final changed = await Navigator.of(context).push<bool>(fadeRoute(_ScheduleEditor(c, x)));
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = this.t, l = list;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(tr('Limits & schedules', 'الحدود والمواعيد'), onBack: () => Navigator.of(context).pop()),
              Expanded(
                child: t == null || l == null
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                          children: [
                            _section(tr('Daily limit', 'الحد اليومي')),
                            PopIn(
                              child: _Card(
                                emoji: '⏳',
                                title: t.schoolDayLimitMin == t.weekendLimitMin
                                    ? tr('${hm(t.schoolDayLimitMin)} every day', '${hm(t.schoolDayLimitMin)} كل يوم')
                                    : tr(
                                        '${hm(t.schoolDayLimitMin)} on school days',
                                        '${hm(t.schoolDayLimitMin)} أيام الدراسة',
                                      ),
                                sub: t.schoolDayLimitMin == t.weekendLimitMin
                                    ? tr('Same on weekends', 'نفس الوقت في الويك إند')
                                    : tr(
                                        '${hm(t.weekendLimitMin)} on weekends (Fri, Sat)',
                                        '${hm(t.weekendLimitMin)} في الويك إند (جمعة وسبت)',
                                      ),
                                trailing: const Icon(Icons.chevron_right_rounded, color: grey, size: 26),
                                onTap: () async {
                                  if (await editLimits(context, c, t)) _load();
                                },
                              ),
                            ),
                            const SizedBox(height: 22),
                            _section(tr('Schedules', 'المواعيد')),
                            Text(
                              tr(
                                "$first's phone locks at these times. $first gets a warning 5 minutes before.",
                                'تليفون $first بيتقفل في المواعيد دي، و$first بيجيله تنبيه قبلها بـ 5 دقايق.',
                              ),
                              style: const TextStyle(fontSize: 14, color: grey, height: 1.35),
                            ),
                            const SizedBox(height: 12),
                            if (l.isEmpty)
                              PopIn(
                                delay: 80,
                                child: Container(
                                  padding: const EdgeInsets.all(20),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1ECFF),
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: Column(
                                    children: [
                                      const Text('🌙', style: TextStyle(fontSize: 44)),
                                      const SizedBox(height: 6),
                                      Text(
                                        tr('No schedules yet', 'مفيش مواعيد لسه'),
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: navy),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tr(
                                          'Start with Bedtime: the phone sleeps when $first does.',
                                          'ابدأ بوقت النوم: التليفون ينام لما $first ينام.',
                                        ),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: grey),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              for (final (i, s) in l.indexed)
                                PopIn(
                                  delay: 60 * i,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _Card(
                                      emoji: s.icon,
                                      title: known(s.name),
                                      sub: '${clockTime(s.start)} – ${clockTime(s.end)} · ${daysText(s.days)}',
                                      dim: !s.enabled,
                                      trailing: Switch(value: s.enabled, onChanged: (v) => _toggle(s, v)),
                                      onTap: () => _edit(s),
                                    ),
                                  ),
                                ),
                            const SizedBox(height: 6),
                            if (l.length < 6)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(56),
                                  foregroundColor: blue,
                                  side: const BorderSide(color: Color(0xFFBBD7F5), width: 1.5),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                                ),
                                onPressed: () => _edit(),
                                icon: const Icon(Icons.add_rounded),
                                label: Text(
                                  tr('Add a schedule', 'ضيف ميعاد'),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                                ),
                              ),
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

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: navy),
    ),
  );
}

class _Card extends StatelessWidget {
  final String emoji, title, sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool dim;
  const _Card({
    required this.emoji,
    required this.title,
    required this.sub,
    this.trailing,
    this.onTap,
    this.dim = false,
  });

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: AnimatedOpacity(
      opacity: dim ? 0.55 : 1,
      duration: const Duration(milliseconds: 200),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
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
                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: navy),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(fontSize: 13.5, color: grey, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    ),
  );
}

/// Add / change one schedule: icon, name, from–to, days. Delete for an existing one.
class _ScheduleEditor extends StatefulWidget {
  final Child child;
  final Schedule s;
  const _ScheduleEditor(this.child, this.s);

  @override
  State<_ScheduleEditor> createState() => _ScheduleEditorState();
}

class _ScheduleEditorState extends State<_ScheduleEditor> {
  static const icons = ['🌙', '🎒', '📚', '🍽️', '🕌', '⚽', '🎨', '⏰'];
  late final name = TextEditingController(text: known(widget.s.name));
  late String icon = widget.s.icon, start = widget.s.start, end = widget.s.end;
  late final days = {...widget.s.days};
  String? error;
  bool busy = false;

  bool get isNew => widget.s.id == null;

  Future<void> _time(bool isStart) async {
    final now = (isStart ? start : end).split(':').map(int.parse).toList();
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: now[0], minute: now[1]),
    );
    if (t == null) return;
    final v = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    setState(() => isStart ? start = v : end = v);
  }

  Future<void> _save() async {
    final n = name.text.trim();
    if (n.isEmpty) return setState(() => error = tr('Give it a name', 'اكتب اسم'));
    if (days.isEmpty) return setState(() => error = tr('Pick at least one day', 'اختار يوم واحد على الأقل'));
    if (start == end) {
      return setState(() => error = tr("Start and end can't be the same", 'البداية والنهاية مينفعش يبقوا زي بعض'));
    }
    if (lockedMinutes(start, end) > _longLock) {
      final sure = await pickOne<bool>(
        context,
        tr(
          'Lock the phone for ${hoursWords(lockedMinutes(start, end))}, from ${clockTime(start)} to ${clockTime(end)}?',
          'التليفون هيفضل مقفول ${hoursWords(lockedMinutes(start, end))}، من ${clockTime(start)} لحد ${clockTime(end)}؟',
        ),
        [(tr('No, change the times', 'لأ، أغيّر الوقت'), false, '✏️'), (tr('Yes, save it', 'أيوه، احفظ'), true, '🔒')],
      );
      if (sure != true || !mounted) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final s = Schedule(
      id: widget.s.id,
      name: n,
      icon: icon,
      days: [
        for (final d in _days)
          if (days.contains(d)) d,
      ],
      start: start,
      end: end,
      enabled: widget.s.enabled,
    );
    try {
      if (isNew) {
        await Api.addSchedule(widget.child.id, s);
      } else {
        await Api.updateSchedule(widget.child.id, s.id!, s.toJson());
      }
      HapticFeedback.lightImpact();
      if (mounted) {
        toast(context, tr('$n saved ✓', '$n اتحفظ ✓'), above: 16);
        Navigator.of(context).pop(true);
      }
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.friendly;
        });
      }
    }
  }

  Future<void> _delete() async {
    setState(() => busy = true);
    try {
      await Api.deleteSchedule(widget.child.id, widget.s.id!);
      if (mounted) {
        toast(context, tr('${known(widget.s.name)} removed', '${known(widget.s.name)} اتشال'), above: 16);
        Navigator.of(context).pop(true);
      }
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.friendly;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final overnight = end.compareTo(start) < 0;
    Widget timeBox(String label, String value, bool isStart) => Expanded(
      child: Pressable(
        onTap: () => _time(isStart),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              Text(
                label,
                style: const TextStyle(color: grey, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  clockTime(value),
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(
                isNew ? tr('New schedule', 'ميعاد جديد') : known(widget.s.name),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in icons)
                          Pressable(
                            onTap: () => setState(() => icon = e),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 50,
                              height: 50,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: icon == e ? const Color(0xFFE3F0FD) : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: icon == e ? blue : line, width: icon == e ? 2 : 1),
                              ),
                              child: Text(e, style: const TextStyle(fontSize: 24)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: name,
                      maxLength: 30,
                      decoration: InputDecoration(
                        labelText: tr('Name', 'الاسم'),
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        timeBox(tr('From', 'من'), start, true),
                        const SizedBox(width: 12),
                        timeBox(tr('To', 'لحد'), end, false),
                      ],
                    ),
                    if (start != end)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          [
                            tr(
                              'Locked for ${hoursWords(lockedMinutes(start, end))}',
                              'مقفول ${hoursWords(lockedMinutes(start, end))}',
                            ),
                            if (overnight) tr('ends the next day', 'بيخلص تاني يوم'),
                          ].join(' · '),
                          style: TextStyle(
                            color: lockedMinutes(start, end) > _longLock ? red : grey,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    Text(
                      tr('Days', 'الأيام'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: navy),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in _days)
                          FilterChip(
                            label: Text((Lang.ar ? _dayAr : _dayEn)[d]!),
                            selected: days.contains(d),
                            showCheckmark: false,
                            selectedColor: const Color(0xFFE3F0FD),
                            labelStyle: TextStyle(fontWeight: FontWeight.w800, color: days.contains(d) ? blue : navy),
                            onSelected: (v) => setState(() => v ? days.add(d) : days.remove(d)),
                          ),
                      ],
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: const TextStyle(color: red, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                  children: [
                    BigButton(tr('Save', 'احفظ'), busy: busy, onTap: busy ? null : _save),
                    if (!isNew)
                      TextButton(
                        onPressed: busy ? null : _delete,
                        child: Text(
                          tr('Remove this schedule', 'امسح الميعاد ده'),
                          style: const TextStyle(color: red, fontWeight: FontWeight.w800),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
