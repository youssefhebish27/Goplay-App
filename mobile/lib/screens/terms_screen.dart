// P-33 Privacy & Terms (opened from the link on P-02 and from Settings; Back keeps the form as it was).
// Two tabs, each with its own short summary, then clear sections with a few points each.
// Keep this true to what the app really does (for example: the phone sends the top apps used).
import 'package:material_ui/material_ui.dart';

import '../lang.dart';
import '../theme.dart';

const _updated = ('11 December 2026', '11 ديسمبر 2026');

class _Section {
  final IconData icon;
  final Color tint, color;
  final String title;
  final List<String> points;
  const _Section(this.icon, this.tint, this.color, this.title, this.points);
}

class TermsScreen extends StatelessWidget {
  final int tab; // 0 = Privacy Policy, 1 = Terms of Use
  const TermsScreen({super.key, this.tab = 0});

  static const _blue = (Color(0xFFE3F0FD), Color(0xFF1E6FD9));
  static const _green = (Color(0xFFE6F7EC), Color(0xFF1F9D63));
  static const _amber = (Color(0xFFFFF3D6), Color(0xFFB7791F));
  static const _purple = (Color(0xFFF1ECFF), Color(0xFF5B45D9));
  static const _red = (Color(0xFFFFE9E6), Color(0xFFD6453D));

  static _Section _s(IconData i, (Color, Color) c, String title, List<String> points) =>
      _Section(i, c.$1, c.$2, title, points);

  List<_Section> get _privacy => [
    _s(Icons.person_outline_rounded, _blue, tr('About you', 'عنك انت'), [
      tr('Your name, email and, if you add it, your phone number.', 'اسمك وإيميلك، ورقم تليفونك لو ضفته.'),
      tr(
        'Your password and Parent PIN are stored scrambled (hashed). Nobody can read them, not even us.',
        'كلمة السر والـ PIN بيتحفظوا متشفرين. محدش يقدر يقراهم، ولا حتى إحنا.',
      ),
    ]),
    _s(Icons.child_care_rounded, _purple, tr('About your child', 'عن طفلك'), [
      tr(
        'First name, age group, interests and the hero they pick.',
        'الاسم الأول، والسن، والاهتمامات، والبطل اللي اختاره.',
      ),
      tr('No birth date, school, face photos or location.', 'مفيش تاريخ ميلاد ولا مدرسة ولا صور وش ولا مكان.'),
    ]),
    _s(Icons.phone_android_rounded, _green, tr("From your child's phone", 'من تليفون طفلك'), [
      tr('The phone model and Android version.', 'موديل التليفون ونسخة أندرويد.'),
      tr('Minutes used each day, for the last 7 days.', 'الدقايق اللي اتستخدمت كل يوم، لآخر 7 أيام.'),
      tr(
        'The apps used most and for how long (app name and icon only).',
        'أكتر الأبلكيشنز استخدامًا ومدتها (اسم الأبلكيشن وأيقونته بس).',
      ),
      tr('Whether the protection settings are on.', 'هل إعدادات الحماية شغالة ولا لأ.'),
      tr(
        'We never see messages, photos, websites, or what is on the screen.',
        'عمرنا ما بنشوف الرسايل ولا الصور ولا المواقع ولا اللي على الشاشة.',
      ),
    ]),
    _s(Icons.tune_rounded, _amber, tr('What we use it for', 'بنستخدمه في إيه'), [
      tr('To show you screen time and the top apps.', 'عشان نوريك وقت الشاشة وأكتر الأبلكيشنز.'),
      tr(
        'To lock and unlock the phone when you or a schedule says so.',
        'عشان نقفل ونفتح التليفون لما انت أو المواعيد تقول.',
      ),
      tr(
        'To send you notifications, and the email to reset your password.',
        'عشان نبعتلك الإشعارات، وإيميل تغيير كلمة السر.',
      ),
    ]),
    _s(Icons.lock_outline_rounded, _blue, tr('Who can see it', 'مين يقدر يشوفه'), [
      tr('Only you, when you are logged in.', 'انت بس، وانت داخل على حسابك.'),
      tr('We never sell your data and there are no ads.', 'عمرنا ما بنبيع بياناتك، ومفيش إعلانات.'),
      tr(
        'It is sent over a secure connection and kept on protected servers.',
        'بتتبعت على اتصال آمن، وبتتحفظ على سيرفرات محمية.',
      ),
    ]),
    _s(Icons.delete_outline_rounded, _red, tr('You are in control', 'القرار في إيدك'), [
      tr(
        'Disconnect a phone at any time. The child keeps their hero and settings.',
        'افصل أي تليفون في أي وقت. الطفل بيفضل ببطله وإعداداته.',
      ),
      tr(
        'Delete a child, or your whole account, from Settings. Their data goes with it.',
        'امسح طفل، أو حسابك كله، من الإعدادات. والبيانات بتتمسح معاه.',
      ),
      tr(
        'Deleted notifications are kept 7 days, then removed for good.',
        'الإشعارات اللي بتتمسح بتفضل 7 أيام، وبعدين بتتشال نهائي.',
      ),
    ]),
  ];

  List<_Section> get _terms => [
    _s(Icons.family_restroom_rounded, _purple, tr('Who can use GoPlay', 'مين يقدر يستخدم GoPlay'), [
      tr('A parent or guardian, 18 or older, sets it up.', 'أب أو أم أو ولي أمر، 18 سنة أو أكبر، هو اللي بيجهّزه.'),
      tr(
        "Use it only on the phone of a child you are responsible for, and tell your child it's there.",
        'استخدمه بس على تليفون طفل انت مسؤول عنه، وقول لطفلك إنه موجود.',
      ),
    ]),
    _s(Icons.key_rounded, _blue, tr('Your account', 'حسابك'), [
      tr('Keep your password and Parent PIN to yourself.', 'خلّي كلمة السر والـ PIN ليك انت بس.'),
      tr('What happens in your account is your responsibility.', 'أي حاجة بتحصل في حسابك مسؤوليتك.'),
    ]),
    _s(Icons.call_rounded, _green, tr('Calls always work', 'المكالمات شغالة دايمًا'), [
      tr(
        'GoPlay never blocks phone calls or emergency calls, even when the phone is locked.',
        'GoPlay عمره ما بيمنع المكالمات ولا مكالمات الطوارئ، حتى والتليفون مقفول.',
      ),
    ]),
    _s(Icons.info_outline_rounded, _amber, tr("What GoPlay can and can't do", 'GoPlay يقدر يعمل إيه وما يقدرش إيه'), [
      tr('GoPlay helps you; it does not replace you.', 'GoPlay بيساعدك، مش بيعمل مكانك.'),
      tr(
        'Some phones (like Xiaomi) can turn our settings off after an update. GoPlay tells you when that happens.',
        'بعض التليفونات (زي شاومي) ممكن تقفل إعداداتنا بعد تحديث. GoPlay بيقولك لما ده يحصل.',
      ),
      tr(
        'Times and numbers can be a little off while the phone is offline.',
        'الأوقات والأرقام ممكن تفرق شوية والتليفون من غير نت.',
      ),
    ]),
    _s(Icons.block_rounded, _red, tr('Fair use', 'استخدام محترم'), [
      tr("Don't use GoPlay to harm or spy on anyone.", 'ما تستخدمش GoPlay عشان تأذي أو تتجسس على حد.'),
      tr("Don't try to break, copy or misuse the app.", 'ما تحاولش تبوّظ الأبلكيشن أو تنسخه أو تسيء استخدامه.'),
    ]),
    _s(Icons.update_rounded, _blue, tr('Changes', 'التغييرات'), [
      tr(
        'GoPlay is a student graduation project. We may change these terms; the date at the top shows the latest version.',
        'GoPlay مشروع تخرج لطلبة. ممكن نغيّر الشروط دي، والتاريخ اللي فوق بيوضح آخر نسخة.',
      ),
      tr(
        'You can stop using GoPlay and delete your account at any time.',
        'تقدر توقف استخدام GoPlay وتمسح حسابك في أي وقت.',
      ),
    ]),
  ];

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    initialIndex: tab,
    child: Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(tr('Privacy & Terms', 'الخصوصية والشروط')),
              Container(
                margin: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: const Color(0xFFE9EEF5), borderRadius: BorderRadius.circular(16)),
                child: TabBar(
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: const [BoxShadow(color: Color(0x140B1B3F), blurRadius: 6, offset: Offset(0, 2))],
                  ),
                  labelColor: navy,
                  unselectedLabelColor: grey,
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'Nunito',
                    fontFamilyFallback: [arabicFont],
                  ),
                  tabs: [
                    Tab(text: tr('Privacy Policy', 'الخصوصية')),
                    Tab(text: tr('Terms of Use', 'الشروط')),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _Page(
                      icon: Icons.shield_outlined,
                      title: tr('Your privacy', 'خصوصيتك'),
                      summary: tr(
                        'We keep only what GoPlay needs to help with screen time. We never sell it, and there are no ads.',
                        'بنحتفظ بس باللي GoPlay محتاجه عشان يساعد في وقت الشاشة. عمرنا ما بنبيعه، ومفيش إعلانات.',
                      ),
                      gradient: const [Color(0xFF2F80ED), Color(0xFF5B8DEF)],
                      sections: _privacy,
                    ),
                    _Page(
                      icon: Icons.handshake_outlined,
                      title: tr('The rules, simply', 'القواعد ببساطة'),
                      summary: tr(
                        'What you agree to when you use GoPlay, in plain words.',
                        'اللي بتوافق عليه لما تستخدم GoPlay، بكلام بسيط.',
                      ),
                      gradient: const [Color(0xFF7B5CF5), Color(0xFF5B45D9)],
                      sections: _terms,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Page extends StatelessWidget {
  final IconData icon;
  final String title, summary;
  final List<Color> gradient;
  final List<_Section> sections;
  const _Page({
    required this.icon,
    required this.title,
    required this.summary,
    required this.gradient,
    required this.sections,
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
    children: [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              summary,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.95),
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                tr('Last updated ${_updated.$1}', 'آخر تحديث ${_updated.$2}'),
                style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      for (final s in sections)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Color(0x0D0B1B3F), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: s.tint, borderRadius: BorderRadius.circular(12)),
                    child: Icon(s.icon, color: s.color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.title,
                      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: navy),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final p in s.points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 7),
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(p, style: const TextStyle(fontSize: 14.5, color: Color(0xFF4A5A70), height: 1.45)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
    ],
  );
}
