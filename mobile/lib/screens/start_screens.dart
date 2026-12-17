// F1 First launch (S-01 Splash is in splash_screen.dart) → S-02 Choose language → S-03..S-05 Onboarding → S-06 Welcome.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../lang.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'child_screens.dart';
import 'login_screens.dart';
import 'create_account_screen.dart';

/// S-02 Choose your language. Tapping a card switches the app at once (Arabic = right-to-left), so the
/// child or parent sees it before going on. It can be changed any time in Settings.
class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen> {
  Future<void> _pick(String code) async {
    HapticFeedback.selectionClick();
    await Lang.set(code);
    if (mounted) setState(() {});
  }

  Future<void> _continue() async {
    await Lang.set(Lang.code);
    if (mounted) goTo(context, const OnboardingScreen());
  }

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final top = [
      Image.asset('assets/logo.png', width: wide ? 160 : 120, cacheWidth: 360),
      const SizedBox(height: 22),
      Text(
        tr('Choose your language', 'اختار لغتك'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 6),
      Text(
        tr('You can change it any time in Settings.', 'تقدر تغيّرها في أي وقت من الإعدادات.'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, color: grey),
      ),
    ];
    final cards = [
      _LangCard('assets/icons/lang_en.png', 'English', 'الإنجليزية', !Lang.ar, () => _pick('en')),
      const SizedBox(height: 14),
      _LangCard('assets/icons/lang_ar.png', 'العربية', 'Arabic', Lang.ar, () => _pick('ar')),
    ];
    final button = BigButton(tr('Continue', 'يلا بينا'), onTap: _continue);
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          maxWidth: wide ? 1000 : 560,
          child: FillScroll(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: wide
                // tablet sideways: the logo on the left, the choices and Continue on the right
                ? Row(
                    children: [
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: top),
                      ),
                      const SizedBox(width: 48),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [...cards, const SizedBox(height: 28), button],
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      const Spacer(), // the choices sit in the middle on tall screens
                      ...top,
                      const SizedBox(height: 26),
                      ...cards,
                      const Spacer(flex: 2),
                      button,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _LangCard extends StatelessWidget {
  final String icon, title, sub;
  final bool selected;
  final VoidCallback onTap;
  const _LangCard(this.icon, this.title, this.sub, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) => _card();

  Widget _card() => Material(
    color: Colors.white,
    elevation: selected ? 0 : 2,
    shadowColor: const Color(0x22000000),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: selected ? blue : Colors.transparent, width: 2.5),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Image.asset(icon, width: 54, height: 54, cacheWidth: 160),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: navy),
                  ),
                  Text(sub, style: const TextStyle(fontSize: 13, color: grey)),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? blue : const Color(0xFFC9D0DA),
              size: 28,
            ),
          ],
        ),
      ),
    ),
  );
}

/// S-03, S-04, S-05 Onboarding (swipe or Next; Skip → S-06).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final pages = PageController();
  int page = 0;

  List<(String, String, String)> get _slides => [
    (
      'assets/icons/onb1.png',
      tr('Less Screen Time, More Real Fun!', 'شاشة أقل، ومرح حقيقي أكتر!'),
      tr(
        'Take a break from screens and enjoy fun activities in the real world.',
        'خد بريك من الشاشات واستمتع بأنشطة حلوة في الحقيقة.',
      ),
    ),
    (
      'assets/icons/onb2.png',
      tr('Turn Tasks Into Adventures.', 'حوّل المهام لمغامرات.'),
      tr(
        'Complete daily quests, build cool habits, and have fun along the way!',
        'خلّص مهام كل يوم، واتعلّم عادات حلوة، واتبسط وانت بتعمل كده!',
      ),
    ),
    (
      'assets/icons/onb3.png',
      tr('Complete, Earn & Get Rewards.', 'خلّص، اكسب، وخد مكافآت.'),
      tr(
        'Finish your challenges, earn points, and unlock exciting rewards along the way!',
        'خلّص تحدياتك، اجمع نقط، وافتح مكافآت حلوة!',
      ),
    ),
  ];

  Future<void> _done() async {
    await Store.set('onboarded', '1');
    if (mounted) goTo(context, const WelcomeScreen());
  }

  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  /// One page: the picture over the words, or (tablet sideways) the picture beside them.
  Widget _slide(String pic, String title, String text, bool wide) {
    final words = [
      Text(
        title,
        textAlign: wide ? TextAlign.start : TextAlign.center,
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: navy, height: 1.2),
      ),
      const SizedBox(height: 10),
      Text(
        text,
        textAlign: wide ? TextAlign.start : TextAlign.center,
        style: const TextStyle(fontSize: 15.5, color: grey, height: 1.4),
      ),
    ];
    final picture = Image.asset(pic, cacheWidth: 700, fit: BoxFit.contain);
    if (wide) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Row(
          children: [
            Expanded(flex: 5, child: picture),
            const SizedBox(width: 40),
            Expanded(
              flex: 4,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: words,
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(child: picture),
          const SizedBox(height: 24),
          ...words,
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slides = _slides;
    final last = page == slides.length - 1;
    final wide = isWide(context);
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          maxWidth: wide ? 1000 : 560,
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: TextButton(
                    onPressed: _done,
                    child: Text(
                      tr('Skip', 'تخطي'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: grey),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: PageView(
                  controller: pages,
                  onPageChanged: (p) => setState(() => page = p),
                  children: [for (final (pic, title, text) in slides) _slide(pic, title, text, wide)],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == page ? 22 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == page ? blue : const Color(0xFFCCD5E0),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              Container(
                constraints: const BoxConstraints(maxWidth: 520),
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 16),
                child: BigButton(
                  last ? tr('Get Started', 'يلا نبدأ') : tr('Next', 'التالي'),
                  onTap: last
                      ? _done
                      : () => pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// S-06 "Welcome to GoPlay!" — parent or child? (from the parent pairing module, now in 2 languages)
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final top = [
      Image.asset('assets/logo.png', width: wide ? 190 : 150, cacheWidth: 420),
      const SizedBox(height: 24),
      Text(
        tr('Welcome to GoPlay!', 'أهلًا بيك في GoPlay!'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 8),
      Text(
        tr('Choose how you want to start your adventure.', 'اختار هتبدأ مغامرتك إزاي.'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, color: grey),
      ),
    ];
    final cards = [
      _RoleCard(
        picture: 'assets/role_parent.png',
        title: tr("I'm a Parent", 'أنا أب / أم'),
        sub: tr('Screen time, missions and rewards.', 'وقت الشاشة والمهام والمكافآت.'),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CreateAccountScreen())),
      ),
      const SizedBox(height: 14),
      _RoleCard(
        picture: Lang.ar ? 'assets/icons/role_child_ar.png' : 'assets/role_child.png',
        title: tr("I'm a Child", 'أنا طفل'),
        sub: tr('Connect this phone to your parent.', 'اربط الموبايل ده بأهلك.'),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChildConnectScreen())),
      ),
    ];
    final login = [
      Text(
        tr('Already have a parent account?', 'عندك حساب أهل بالفعل؟'),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: grey),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen())),
        child: Text(
          tr('Log In', 'سجّل دخول'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: blue),
        ),
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          maxWidth: wide ? 1000 : 560,
          child: FillScroll(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: wide
                // tablet sideways: the logo and hello on the left, the two choices on the right
                ? Row(
                    children: [
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: top),
                      ),
                      const SizedBox(width: 48),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [...cards, const SizedBox(height: 28), ...login],
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      const Spacer(flex: 2),
                      ...top,
                      const SizedBox(height: 28),
                      ...cards,
                      const Spacer(flex: 3),
                      ...login,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String picture, title, sub;
  final VoidCallback onTap;
  const _RoleCard({required this.picture, required this.title, required this.sub, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 2,
    shadowColor: const Color(0x22000000),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Image.asset(picture, width: 58, height: 58, cacheWidth: 168),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy),
                  ),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(fontSize: 13, color: grey)),
                ],
              ),
            ),
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: Color(0xFFF1F3F7), shape: BoxShape.circle),
              child: Icon(Icons.chevron_right, color: navy),
            ),
          ],
        ),
      ),
    ),
  );
}
