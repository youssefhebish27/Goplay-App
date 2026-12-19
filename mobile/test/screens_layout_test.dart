// Renders the new child screens and the parent Settings at many screen sizes (phone → tablet,
// portrait and landscape), fails on any overflow, and saves a picture of each (build/screen_shots/*.png).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goplay_test/api.dart';
import 'package:goplay_test/lang.dart';
import 'package:goplay_test/screens/home_screen.dart';
import 'package:goplay_test/screens/child_detail_screen.dart';
import 'package:goplay_test/screens/child_hub_screen.dart';
import 'package:goplay_test/screens/add_child_screen.dart';
import 'package:goplay_test/screens/connect_screen.dart';
import 'package:goplay_test/screens/create_account_screen.dart';
import 'package:goplay_test/screens/delete_account_screen.dart';
import 'package:goplay_test/screens/hero_screen.dart';
import 'package:goplay_test/screens/limits_screen.dart';
import 'package:goplay_test/screens/login_screens.dart';
import 'package:goplay_test/screens/pin_screens.dart';
import 'package:goplay_test/screens/reward_screen.dart';
import 'package:goplay_test/screens/rules_screen.dart';
import 'package:goplay_test/screens/start_screens.dart';
import 'package:goplay_test/screens/child_mode_screens.dart';
import 'package:goplay_test/screens/child_screens.dart';
import 'package:goplay_test/screens/my_hero_screen.dart';
import 'package:goplay_test/screens/protect_screen.dart';
import 'package:goplay_test/screens/settings_screens.dart';
import 'package:goplay_test/screens/terms_screen.dart';
import 'package:goplay_test/setup.dart';
import 'package:goplay_test/theme.dart';
import 'package:goplay_test/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// The child's own phone screens need every permission on (or they go back to C-02).
var _allOn = false;
bool _opened = false; // the parent opened the child's phone during Bedtime

Future<void> _fonts() async {
  final f = FontLoader('Nunito');
  for (final w in ['400', '600', '700', '800', '900']) {
    final file = File('assets/fonts/Nunito-$w.ttf');
    if (file.existsSync()) f.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await f.load();
  final ar = FontLoader(arabicFont);
  for (final w in ['400', '600', '700', '800']) {
    ar.addFont(Future.value(ByteData.sublistView(File('assets/fonts/BalooBhaijaan2-$w.ttf').readAsBytesSync())));
  }
  await ar.load();
}

void main() {
  final sizes = {
    'phone_small': const Size(320, 568),
    'phone': const Size(360, 740),
    'phone_landscape': const Size(740, 360),
    'tablet': const Size(800, 1280),
    'tablet_landscape': const Size(1280, 800),
  };
  const kid = ChildModeKid(childId: 'c1', name: 'Ali', character: 'k6_girl_purple', callMe: 'Dad');
  final me = Me.fromJson({
    'id': 'p1',
    'name': 'Youssef',
    'email': 'parent@example.com',
    'phone': '01000000000',
    'hasPin': true,
    'setup': {'step': 'DONE'},
  });
  const link = ChildLink(
    deviceToken: 't',
    deviceId: 'd',
    childName: 'Teto',
    character: 'k4_girl_pink',
    kidsCallMe: 'Dad',
    todayLimitMin: 180,
  );
  Notice notice(String type, {bool read = false, int minAgo = 5, List<String>? missing}) => Notice.fromJson({
    'id': '$type$minAgo',
    'type': type,
    'data': {'childName': 'Ali', 'model': 'Redmi 9A', 'missing': ?missing},
    'createdAt': DateTime.now().subtract(Duration(minutes: minAgo)).toUtc().toIso8601String(),
    'readAt': read ? DateTime.now().toUtc().toIso8601String() : null,
  });
  final ali = Child('c1', 'Ali', 'AGE_6_8', 'k3_boy_red', const ['drawing']);
  // one child on the phone now, one locked by the parent, one with no phone
  // 'OPENED' = the parent opened it during Bedtime
  ScreenTime time(String state, {bool phone = true, bool away = false}) => ScreenTime.fromJson({
    'lockState': state == 'OPENED' ? 'OPEN' : state,
    if (state == 'OPENED') 'openUntil': DateTime(2099, 12, 20, 22, 30).toUtc().toIso8601String(),
    'scheduleName': state == 'SCHEDULE' ? 'Bedtime' : null,
    'inUse': state.startsWith('OPEN') && !away,
    'delivered': true,
    'today': {'usedMin': 64, 'limitMin': 180, 'earnedMin': 0, 'bonusMin': 15, 'allowedMin': 195},
    'rules': {'schoolDayLimitMin': 180, 'weekendLimitMin': 240},
    'schedules': [
      {'name': 'Bedtime', 'end': '07:00', 'activeNow': state == 'SCHEDULE' || state == 'OPENED'},
      {'name': 'School'},
    ],
    'device': phone
        ? {
            'id': 'd1',
            'model': 'samsung SM-T585',
            'androidVersion': '8.1.0',
            'protectionOk': true,
            'lastSeenAt': DateTime.now().subtract(Duration(minutes: away ? 42 : 0)).toUtc().toIso8601String(),
          }
        : null,
  });
  final screens = <String, Widget Function()>{
    'home': () {
      HomeData.ready = HomeData(me, [
        (ali, time('OPEN'), false),
        (Child('c2', 'Mona', 'AGE_6_8', 'k4_girl_pink', const []), time('MANUAL'), false),
        (Child('c3', 'Teto', 'AGE_6_8', null, const []), time('NO_PHONE', phone: false), false),
        (Child('c4', 'Ali Youssef', 'AGE_6_8', 'k1_boy_yellow', const []), time('OPEN', away: true), false),
      ], 3);
      return const HomeScreen(key: ValueKey('home'));
    },
    'child_detail': () => ChildDetailScreen(ali, callMe: 'Dad', time: time('OPEN')),
    'screen_time_bedtime': () => ScreenTimeScreen(ali, protectionOk: true, time: time('SCHEDULE')),
    'home_bedtime': () {
      HomeData.ready = HomeData(me, [(ali, time('SCHEDULE'), false)], 0);
      return const HomeScreen(key: ValueKey('home_bedtime'));
    },
    'screen_time_opened': () => ScreenTimeScreen(ali, protectionOk: true, time: time('OPENED')),
    'home_opened': () {
      HomeData.ready = HomeData(me, [(ali, time('OPENED'), false)], 0);
      return const HomeScreen(key: ValueKey('home_opened'));
    },
    'screen_time': () => ScreenTimeScreen(ali, protectionOk: true, time: time('OPEN')),
    // every screen a parent or a child meets, first time and every day
    'language': () => const LanguageScreen(),
    'welcome': () => const WelcomeScreen(),
    'onboarding': () => const OnboardingScreen(),
    'login': () => const LoginScreen(email: 'parent@example.com'),
    'create_account': () => const CreateAccountScreen(),
    'account_created': () => const AccountCreatedScreen(),
    'forgot_password': () => const ForgotPasswordScreen(),
    'check_email': () => const CheckEmailScreen(email: 'parent@example.com'),
    'new_password': () => const NewPasswordScreen(token: 't'),
    'link_expired': () => const LinkExpiredScreen(email: 'parent@example.com'),
    'password_changed': () => const PasswordChangedScreen(email: 'parent@example.com'),
    'create_pin': () => const CreatePinScreen(),
    'pin_ready': () => const PinReadyScreen(),
    'change_pin': () => const ChangePinScreen(),
    'change_pin_new': () => const ChangePinScreen(startAt: 1),
    'change_pin_again': () => const ChangePinScreen(startAt: 2),
    'change_pin_done': () => const ChangePinScreen(startAt: 3),
    'add_child': () => const AddChildScreen(),
    'hero_pick': () => HeroPickScreen(childName: 'Ali', save: (_) async {}, next: (_) => const SizedBox()),
    'rules': () => const RulesScreen(),
    'limits': () => LimitsScreen(ali),
    'connect': () {
      Setup.reset(); // the code asked by the Reward Shop test belongs to that test
      return ConnectScreen(ali);
    },
    'reward_edit': () => const RewardEditScreen(),
    'reward_shop': () => RewardShopScreen(ali),
    'change_password': () => const ChangePasswordScreen(),
    'add_password': () => const ChangePasswordScreen(add: true),
    'delete_account': () => const DeleteAccountScreen(),
    'exit_child_mode': () => const ExitChildModeScreen(kid),
    'privacy': () => const TermsScreen(),
    'terms': () => const TermsScreen(tab: 1),
    'notice_cards': () => Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          NoticeCard(notice('PROTECTION_OFF')),
          NoticeCard(notice('PROTECTION_OFF', missing: ['usage', 'admin'])),
          NoticeCard(notice('DEVICE_CONNECTED', minAgo: 90)),
          NoticeCard(notice('PROTECTION_ON', read: true, minAgo: 3000)),
        ],
      ),
    ),
    'password_strength': () => Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            for (final p in ['abc', 'abcd1234', 'Abcd1234!xyz']) PasswordStrength(TextEditingController(text: p)),
          ],
        ),
      ),
    ),
    'child_hi': () => const ChildHiScreen(link),
    'protect': () => const ProtectScreen(link),
    'childmode_home': () => const ChildReadyScreen.childMode(kid),
    'childmode_shop': () => const ChildReadyScreen.childMode(kid, startTab: 1),
    'child_home': () => const ChildReadyScreen(link),
    'child_time': () => const ChildReadyScreen(link, startTab: 1),
    'child_home_opened': () => const ChildReadyScreen(link, key: ValueKey('opened')),
    'child_time_opened': () => const ChildReadyScreen(link, key: ValueKey('opened2'), startTab: 1),
    'child_shop': () => const ChildReadyScreen(link, startTab: 2),
    'my_hero': () => MyHeroScreen(current: 'k1_boy_yellow', save: (_) async {}),
    'settings': () => Scaffold(
      body: SafeArea(
        child: SettingsTab(
          me: me,
          kids: [(Child('c1', 'Ali', 'AGE_6_8', 'k3_boy_red', const []), null)],
          onChanged: () {},
        ),
      ),
    ),
  };

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final ch in ['goplay_test/device', 'goplay/lock']) {
      // no phone in tests: the protect screen's calls get an empty answer
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(ch),
        (call) async => switch (call.method) {
          'getStatus' when _allOn => {
            for (final k in ['accessibility', 'usage', 'overlay', 'battery', 'notifications', 'admin']) k: true,
          },
          'getStatus' || 'info' || 'debugInfo' => <String, dynamic>{},
          'getState' => <String, dynamic>{
            'state': 'OPEN',
            'usedMin': 75,
            'allowedMin': 210,
            'limitMin': 180,
            'minutesLeft': _opened ? 60 : 135,
            if (_opened) 'until': DateTime(2099, 12, 20, 22, 30).millisecondsSinceEpoch,
            'schedules': [
              {
                'name': 'School',
                'start': '08:00',
                'end': '14:00',
                'days': ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'],
              },
              {
                'name': 'Bedtime',
                'start': '21:00',
                'end': '07:00',
                'days': ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'],
              },
            ],
          },
          _ => null,
        },
      );
    }
    final pairing = jsonEncode(link.toJson()); // the child's phone is connected
    final binding = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    binding.setMockMethodCallHandler(
      const MethodChannel('goplay_test/store'),
      (call) async => call.method == 'get' && (call.arguments as Map?)?['key'] == 'pairing' ? pairing : null,
    );
    binding.setMockMethodCallHandler(const MethodChannel('goplay/lock/events'), (_) async => null);
    await _fonts();
    await HeroFace.loadPoses();
  });

  for (final lang in ['en', 'ar']) {
    for (final sc in screens.entries) {
      for (final sz in sizes.entries) {
        testWidgets('${sc.key} ${sz.key} $lang', (t) async {
          Lang.notifier.value = lang;
          _allOn = sc.key.startsWith('child_');
          _opened = sc.key.startsWith('child_') && sc.key.endsWith('_opened');
          addTearDown(() => Lang.notifier.value = 'en');
          t.view.physicalSize = sz.value * 2;
          t.view.devicePixelRatio = 2;
          addTearDown(t.view.reset);
          final key = GlobalKey();
          await t.runAsync(() async {
            await t.pumpWidget(
              RepaintBoundary(
                key: key,
                child: MaterialApp(
                  theme: theme,
                  builder: (_, child) => Directionality(
                    textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                    child: child!,
                  ),
                  home: sc.value(),
                ),
              ),
            );
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e);
            }
            await Future<void>.delayed(const Duration(milliseconds: 700)); // PopIn waits on real timers here
          });
          for (var i = 0; i < 12; i++) {
            await t.pump(const Duration(milliseconds: 100));
          }
          await t.runAsync(() async {
            for (final e in find.byType(Image).evaluate()) {
              await precacheImage((e.widget as Image).image, e); // pictures that popped in just now
            }
          });
          await t.pump(const Duration(milliseconds: 100));
          expect(t.takeException(), isNull);
          await t.runAsync(() async {
            final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final img = await b.toImage(pixelRatio: 1);
            final png = await img.toByteData(format: ui.ImageByteFormat.png);
            final f = File('build/screen_shots/${lang}_${sc.key}_${sz.key}.png')..createSync(recursive: true);
            f.writeAsBytesSync(png!.buffer.asUint8List());
          });
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 12)); // let the timers finish
        });
      }
    }
  }

  // Bedtime: the parent's button opens the phone; it no longer says "already locked"
  testWidgets('Unlock during Bedtime asks for how long', (t) async {
    t.view.physicalSize = const Size(400, 850) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.runAsync(() async {
      await t.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(theme: theme, home: screens['screen_time_bedtime']!()),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
    });
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Lock Ali'), findsNothing);
    await t.tap(find.text("🔓 Unlock Ali's phone"));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text("Open Ali's phone during Bedtime"), findsOneWidget);
    for (final o in ['For 15 minutes', 'For 30 minutes', 'For 1 hour', 'Until Bedtime ends (7:00 AM)']) {
      expect(find.text(o), findsOneWidget, reason: o);
    }
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/screen_shots/open_sheet.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  });

  // Xiaomi hides the status bar and says there is no camera to avoid: the card must still start below it
  testWidgets('the top card stays below the camera', (t) async {
    t.view.physicalSize = const Size(720, 1600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    cameraLine = 32;
    addTearDown(() => cameraLine = 28);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(theme: theme, home: const Scaffold(body: SizedBox.expand())),
      ),
    );
    showTopNotice(
      t.element(find.byType(Scaffold)),
      emoji: '⚠️',
      title: "Ali's protection is off",
      text: 'Turned off on the phone: Usage access. Turn it on again from the phone.',
      alert: true,
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    final card = find.ancestor(of: find.text("Ali's protection is off"), matching: find.byType(Material)).first;
    final r = t.getRect(card);
    expect(r.top, greaterThanOrEqualTo(32));
    expect(r.left, greaterThanOrEqualTo(12));
    expect(r.right, lessThanOrEqualTo(360 - 12));
    await t.runAsync(() async {
      final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/screen_shots/top_card.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
    await t.pump(const Duration(seconds: 6));
    await t.pump(const Duration(seconds: 1));
    expect(find.text("Ali's protection is off"), findsNothing);
  });

  // Switching the language: one frame later nothing on the screen is still in English (and nothing is untranslated).
  // names typed by people, brands, and an error that was already on the screen in the old language
  const same = {
    'GoPlay',
    'Google',
    'PIN',
    'Ali',
    'Youssef',
    'Mona',
    'YouTube',
    'Teto',
    'Redmi',
    'Samsung',
    'SM',
    'Android',
    'English',
    'Arabic',
    'QR',
    'Wi',
    'Fi',
  };
  final word = RegExp('[A-Za-z]{2,}');
  for (final sc in screens.entries) {
    testWidgets('${sc.key} flips to Arabic in one frame', (t) async {
      Lang.notifier.value = 'en';
      _allOn = sc.key.startsWith('child_');
      addTearDown(() => Lang.notifier.value = 'en');
      t.view.physicalSize = const Size(800, 2600) * 2;
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(theme: theme, home: sc.value()));
        await Future<void>.delayed(const Duration(milliseconds: 700));
      });
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      unawaited(Lang.set('ar'));
      await t.pump(); // one frame, no time passes
      final left = <String>{};
      for (final e in find.byType(RichText, skipOffstage: false).evaluate()) {
        final text = (e.widget as RichText).text.toPlainText();
        if (text.contains('@') || text.contains('://') || text.startsWith('Something went wrong')) continue;
        if (word.allMatches(text).any((m) => !same.contains(m[0]))) left.add(text);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
      t.takeException();
      expect(left, isEmpty);
    });
  }
}
