// F3 step 1 of 4: P-07 Add your child (+ P-07x errors).
// Nothing is sent yet: the child is saved with his rules on P-08 Continue, so Back from P-08 loses nothing.
import 'package:material_ui/material_ui.dart';

import '../lang.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';
import 'rules_screen.dart';
import 'setup_exit.dart';

final _nameRx = RegExp(r'^[\p{L} ]+$', unicode: true); // letters (Arabic or English) and spaces

class AddChildScreen extends StatefulWidget {
  const AddChildScreen({super.key});

  @override
  State<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends State<AddChildScreen> {
  final d = Setup.draft;
  late final name = TextEditingController(text: d.name);

  @override
  void initState() {
    super.initState();
    loadInterests().then((_) => mounted ? setState(() {}) : null); // the server's list, if it answers
  }

  Map<String, String> errors = {};

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _continue() {
    d.name = name.text.trim();
    final e = <String, String>{};
    if (d.name.length < 2 || d.name.length > 20 || !_nameRx.hasMatch(d.name)) {
      e['name'] = tr('Use 2–20 letters (no numbers or symbols)', 'استخدم من 2 لـ 20 حرف (من غير أرقام أو رموز)');
    }
    if (d.ageGroup == null) e['age'] = tr('Choose an age group', 'اختار السن');
    if (d.interests.length < 2) e['interests'] = tr('Choose at least 2 interests', 'اختار اهتمامين على الأقل');
    if (d.kidsCallMe == null || d.kidsCallMe!.isEmpty) {
      e['call'] = tr('Choose what your child calls you', 'اختار طفلك بيندهلك إزاي');
    }
    setState(() => errors = e);
    if (e.isEmpty) goTo(context, const RulesScreen());
  }

  /// "+ Other": a sheet in the app's style to type your own name (Mommy, Mama Sara …).
  Future<void> _other() async {
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true, // moves up with the keyboard
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _CallNameSheet(
        child: name.text.trim().isEmpty ? tr('your child', 'طفلك') : name.text.trim(),
        start: callNames.contains(known(d.kidsCallMe ?? '')) ? '' : (d.kidsCallMe ?? ''),
      ),
    );
    if (value != null && value.isNotEmpty) {
      setState(() {
        d.kidsCallMe = value;
        errors = {...errors}..remove('call');
      });
    }
  }

  Widget _label(String text, {String? side}) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Row(
      children: [
        Text(
          text,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy),
        ),
        const Spacer(),
        if (side != null) Text(side, style: const TextStyle(fontSize: 12.5, color: grey)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final childName = name.text.trim().isEmpty ? tr('Your child', 'طفلك') : name.text.trim();
    final custom = d.kidsCallMe != null && !callNames.contains(known(d.kidsCallMe ?? ''));
    return SetupBack(
      onBack: () => leaveSetup(context),
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                d.fromHome
                    ? TopBar(
                        tr('Add a child', 'ضيف طفل'),
                        onBack: () => leaveSetup(context),
                        end: CloseSquareButton(onTap: () => leaveSetup(context)),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                        child: Text(
                          tr('Add your child', 'ضيف طفلك'),
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: navy),
                        ),
                      ),
                const StepBar(1),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // The child picks his own hero the first time he opens GoPlay (hero_screen.dart)
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1ECFF),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 86,
                                height: 44,
                                child: Stack(
                                  children: [
                                    for (final (i, c) in const [
                                      'k1_boy_yellow',
                                      'k4_girl_pink',
                                      'k2_boy_green',
                                    ].indexed)
                                      Positioned(
                                        left: i * 21.0,
                                        child: Container(
                                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                                          padding: const EdgeInsets.all(2),
                                          child: HeroAvatar(c, radius: 20),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tr(
                                    'Your child picks their own hero the first time they open GoPlay.',
                                    'طفلك هيختار بطله بنفسه أول مرة يفتح GoPlay.',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: Color(0xFF4A3A99),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Field(
                          tr("Child's name", 'اسم الطفل'),
                          name,
                          hint: tr('Ali', 'علي'),
                          error: errors['name'],
                          onChanged: (_) => setState(() => errors = {...errors}..remove('name')),
                        ),
                        _label(tr('Age group', 'السن')),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final a in ageGroups.entries)
                              Pill(
                                a.value,
                                selected: d.ageGroup == a.key,
                                onTap: () => setState(() => d.ageGroup = a.key),
                              ),
                          ],
                        ),
                        if (errors['age'] != null) ErrorLine(errors['age']!),
                        _label(tr('Interests', 'الاهتمامات'), side: tr('choose at least 2', 'اختار 2 على الأقل')),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final i in interests.entries)
                              Pill(
                                '${i.value.$1} ${Lang.ar ? i.value.$3 : i.value.$2}',
                                selected: d.interests.contains(i.key),
                                onTap: () => setState(
                                  () =>
                                      d.interests.contains(i.key) ? d.interests.remove(i.key) : d.interests.add(i.key),
                                ),
                              ),
                          ],
                        ),
                        if (errors['interests'] != null) ErrorLine(errors['interests']!),
                        _label(
                          // one name for all the children (it is saved on the parent's account)
                          d.fromHome
                              ? tr('Your children call you', 'أطفالك بيندهولك')
                              : tr('$childName calls you', '$childName بيندهلك'),
                          side: tr(
                            'they see "Call ${known(d.kidsCallMe ?? callNames.first)}"',
                            'هيشوف "كلّم ${known(d.kidsCallMe ?? callNames.first)}"',
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final n in callNames)
                              Pill(
                                n,
                                selected: d.kidsCallMe != null && known(d.kidsCallMe!) == n,
                                onTap: () => setState(() => d.kidsCallMe = n),
                              ),
                            Pill(custom ? d.kidsCallMe! : tr('+ Other', '+ تاني'), selected: custom, onTap: _other),
                          ],
                        ),
                        if (errors['call'] != null) ErrorLine(errors['call']!),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: BigButton(tr('Continue', 'متابعة'), onTap: _continue),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The "+ Other" sheet: a few ideas to tap, or type any name (2–20 letters).
class _CallNameSheet extends StatefulWidget {
  final String child, start;
  const _CallNameSheet({required this.child, required this.start});

  @override
  State<_CallNameSheet> createState() => _CallNameSheetState();
}

class _CallNameSheetState extends State<_CallNameSheet> {
  late final text = TextEditingController(text: widget.start);
  String? error;

  static List<String> get ideas => Lang.ar
      ? const ['ماما', 'بابا', 'مامي', 'بابي', 'ماما حبيبتي', 'بابا حبيبي']
      : const ['Mommy', 'Daddy', 'Mummy', 'Papa', 'Mom', 'Dada'];

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void _save() {
    final v = text.text.trim();
    if (v.length < 2 || v.length > 20 || !_nameRx.hasMatch(v)) {
      setState(() => error = tr('Use 2–20 letters (no numbers or symbols)', 'من 2 لـ 20 حرف (من غير أرقام أو رموز)'));
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: PhoneWidth(
      child: SingleChildScrollView(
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
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFFEAF3FC), borderRadius: BorderRadius.circular(14)),
                  child: const Text('💬', style: TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('What does ${widget.child} call you?', '${widget.child} بيناديك بإيه؟'),
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: navy),
                      ),
                      Text(
                        tr(
                          "GoPlay uses it on the child's phone, like 'Call Mommy'.",
                          'GoPlay بيستخدمه على تليفون الطفل، زي "كلّم ماما".',
                        ),
                        style: const TextStyle(fontSize: 13, color: grey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final i in ideas)
                  Pill(
                    i,
                    selected: text.text.trim() == i,
                    onTap: () => setState(() {
                      text.text = i;
                      error = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Field(
              tr('Or type a name', 'أو اكتب اسم'),
              text,
              hint: tr('e.g. Mama Sara', 'مثلًا: ماما سارة'),
              error: error,
              onChanged: (_) => setState(() => error = null),
            ),
            BigButton(tr('Save', 'احفظ'), onTap: _save),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  tr('Cancel', 'إلغاء'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: blue),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
