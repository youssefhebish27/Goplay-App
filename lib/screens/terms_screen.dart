// P-33 Privacy & Terms (opened from the link on P-02; Back keeps the form as it was).
import 'package:material_ui/material_ui.dart';

import '../lang.dart';
import '../theme.dart';

class TermsScreen extends StatelessWidget {
  final int tab; // 0 = Privacy Policy, 1 = Terms of Use
  const TermsScreen({super.key, this.tab = 0});

  @override
  Widget build(BuildContext context) {
    final privacy = [
      (
        '🧒',
        tr('What we keep about your child', 'بنحتفظ بإيه عن طفلك'),
        tr(
          'First name, character, age group and interests. No birth date, school or location.',
          'الاسم الأول، والشخصية، والسن، والاهتمامات. من غير تاريخ ميلاد ولا مدرسة ولا مكان.',
        ),
      ),
      (
        '📱',
        tr('Screen time', 'وقت الشاشة'),
        tr(
          'Only total minutes per day — not which apps or what was seen.',
          'إجمالي الدقايق في اليوم بس — مش أنهي أبلكيشن ولا اتفرج على إيه.',
        ),
      ),
      (
        '📸',
        tr('Photos and AI', 'الصور والذكاء الاصطناعي'),
        tr(
          'Mission photos are private. Our AI checks them; only you and your child can see them.',
          'صور المهام خاصة. الـ AI بيراجعها، ومحدش يشوفها غيرك انت وطفلك.',
        ),
      ),
      (
        '🗑️',
        tr('You are in control', 'القرار في إيدك'),
        tr(
          'Delete any photo, any child or your whole account at any time.',
          'امسح أي صورة أو أي طفل أو حسابك كله في أي وقت.',
        ),
      ),
    ];
    final terms = [
      (
        '👨‍👩‍👧',
        tr('Who can use GoPlay', 'مين يقدر يستخدم GoPlay'),
        tr(
          "A parent or guardian, 18+, sets it up and is responsible for the child's phone.",
          'أب أو أم أو ولي أمر، 18 سنة أو أكبر، هو اللي بيجهّزه ومسؤول عن موبايل الطفل.',
        ),
      ),
      (
        '📞',
        tr('Calls always work', 'المكالمات شغالة دايمًا'),
        tr(
          'GoPlay never blocks phone calls or emergency calls.',
          'GoPlay عمره ما بيمنع المكالمات ولا مكالمات الطوارئ.',
        ),
      ),
      (
        '🤖',
        tr('The AI can make mistakes', 'الـ AI ممكن يغلط'),
        tr(
          "When it isn't sure, you decide. You can always approve a photo yourself.",
          'لما مايبقاش متأكد، انت اللي بتقرر. وتقدر دايمًا توافق على الصورة بنفسك.',
        ),
      ),
      (
        '🚫',
        tr('Fair use', 'استخدام محترم'),
        tr(
          'No harmful missions or rewards. We may remove text that breaks this.',
          'مفيش مهام ولا مكافآت مؤذية. ممكن نشيل أي كلام يخالف ده.',
        ),
      ),
    ];
    return DefaultTabController(
      length: 2,
      initialIndex: tab,
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                TopBar(tr('Privacy & Terms', 'الخصوصية والشروط')),
                TabBar(
                  labelColor: blue,
                  unselectedLabelColor: grey,
                  indicatorColor: blue,
                  labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, fontFamily: 'Nunito'),
                  tabs: [
                    Tab(text: tr('Privacy Policy', 'الخصوصية')),
                    Tab(text: tr('Terms of Use', 'الشروط')),
                  ],
                ),
                Expanded(child: TabBarView(children: [_List(privacy), _List(terms)])),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _List extends StatelessWidget {
  final List<(String, String, String)> rows;
  const _List(this.rows);

  static const _tints = [Color(0xFFE3F0FD), Color(0xFFFFF3D6), Color(0xFFE6F7EC), Color(0xFFF1ECFF), Color(0xFFFFE9E6)];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
    children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF2F80ED), Color(0xFF7B6CF6)]),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            const Text('🛡️', style: TextStyle(fontSize: 40)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                tr(
                  'Simple words, no small print. Your family comes first.',
                  'كلام بسيط من غير حروف صغيرة. عيلتك أولًا.',
                ),
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, height: 1.35),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      for (final (i, (emoji, title, text)) in rows.indexed)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Color(0x0D0B1B3F), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _tints[i % _tints.length], borderRadius: BorderRadius.circular(15)),
                child: Text(emoji, style: const TextStyle(fontSize: 24)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: navy),
                    ),
                    const SizedBox(height: 4),
                    Text(text, style: const TextStyle(fontSize: 14.5, color: grey, height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 6),
      Center(
        child: Text(
          tr('Questions? support@goplay.app', 'أسئلة؟ support@goplay.app'),
          style: const TextStyle(color: grey, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}
