// F3 step 2 of 4: P-08 Screen rules — the daily limit.
// Continue saves everything: kidsCallMe (PATCH /me) → the child (POST or PATCH /children) → the limits (PUT rules).
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';
import 'add_child_screen.dart';
import 'reward_screen.dart';
import 'setup_exit.dart';

String hours(int min) {
  final h = min ~/ 60, m = min % 60;
  if (Lang.ar) return m == 0 ? '$h س' : (h == 0 ? '$m د' : '$h س $m د');
  return m == 0 ? '${h}h' : (h == 0 ? '${m}m' : '${h}h ${m}m');
}

class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  final d = Setup.draft;
  bool busy = false;

  Future<void> _continue() async {
    setState(() => busy = true);
    try {
      // the child, the limits and "they call you", all in one request
      final body = {
        'name': d.name,
        'ageGroup': d.ageGroup,
        'interests': d.interests.toList(),
        'kidsCallMe': ?d.kidsCallMe,
        'rules': {
          'schoolDayLimitMin': d.schoolDayMin,
          'weekendLimitMin': d.weekendDifferent ? d.weekendMin : d.schoolDayMin,
        },
      };
      final child = d.childId == null ? await Api.createChild(body) : await Api.updateChild(d.childId!, body);
      d.childId = child.id;
      if (mounted) goTo(context, RewardShopScreen(child));
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _slider(String title, int value, ValueChanged<int> onChanged) => Column(
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(10)),
            child: Text(
              hours(value),
              style: const TextStyle(fontWeight: FontWeight.w900, color: navy),
            ),
          ),
        ],
      ),
      Slider(
        value: value.toDouble(),
        min: 30,
        max: 480,
        divisions: (480 - 30) ~/ 15, // 15-minute steps
        onChanged: (v) => onChanged(v.round()),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final name = d.name;
    return SetupBack(
      onBack: () => goTo(context, const AddChildScreen()),
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                TopBar(
                  tr('Screen rules', 'قواعد الشاشة'),
                  onBack: () => goTo(context, const AddChildScreen()),
                  end: Setup.draft.fromHome ? CloseSquareButton(onTap: () => leaveSetup(context)) : null,
                ),
                const StepBar(2),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Column(
                      children: [
                        Text(
                          tr('How much screen time for $name?', '$name ياخد وقت شاشة قد إيه؟'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tr(
                            'When the time is used up, the phone locks by itself.',
                            'لما الوقت يخلص، الموبايل بيتقفل لوحده.',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14.5, color: grey),
                        ),
                        const SizedBox(height: 18),
                        Material(
                          // a Material (not a Container): the switch row's tap ripple shows on the white card
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('⏳ Daily limit', '⏳ الحد اليومي'),
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                                ),
                                const SizedBox(height: 10),
                                _slider(
                                  d.weekendDifferent
                                      ? tr('School days · Sun–Thu', 'أيام الدراسة · الأحد–الخميس')
                                      : tr('Every day', 'كل يوم'),
                                  d.schoolDayMin,
                                  (v) => setState(() => d.schoolDayMin = v),
                                ),
                                const Divider(color: line),
                                SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: d.weekendDifferent,
                                  onChanged: (v) => setState(() => d.weekendDifferent = v),
                                  title: Text(
                                    tr('Different limit on weekends', 'حد مختلف في الأجازة'),
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: navy),
                                  ),
                                  subtitle: Text(
                                    tr('Off = the same limit every day', 'مقفول = نفس الحد كل يوم'),
                                    style: const TextStyle(fontSize: 12.5, color: grey),
                                  ),
                                ),
                                if (d.weekendDifferent)
                                  _slider(
                                    tr('Weekend · Fri–Sat', 'الأجازة · الجمعة–السبت'),
                                    d.weekendMin,
                                    (v) => setState(() => d.weekendMin = v),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF3FC),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            tr(
                              '🌙  You can add Bedtime and School schedules later.',
                              '🌙  تقدر تضيف مواعيد النوم والمدرسة بعدين.',
                            ),
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: navy),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: BigButton(tr('Continue', 'متابعة'), busy: busy, onTap: _continue),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
