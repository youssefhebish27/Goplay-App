// Renders the new child screens and the parent Settings at many screen sizes (phone → tablet,
// portrait and landscape), fails on any overflow, and saves a picture of each (build/screen_shots/*.png).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goplay_test/api.dart';
import 'package:goplay_test/lang.dart';
import 'package:goplay_test/screens/login_screens.dart';
import 'package:goplay_test/screens/child_hub_screen.dart';
import 'package:goplay_test/screens/child_mode_screens.dart';
import 'package:goplay_test/screens/child_screens.dart';
import 'package:goplay_test/screens/my_hero_screen.dart';
import 'package:goplay_test/screens/protect_screen.dart';
import 'package:goplay_test/screens/settings_screens.dart';
import 'package:goplay_test/screens/terms_screen.dart';
import 'package:goplay_test/theme.dart';
import 'package:goplay_test/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// The child's own phone screens need every permission on (or they go back to C-02).
var _allOn = false;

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
  Notice notice(String type, {bool read = false, int minAgo = 5}) => Notice.fromJson({
    'id': '$type$minAgo',
    'type': type,
    'data': {'childName': 'Ali', 'model': 'Redmi 9A'},
    'createdAt': DateTime.now().subtract(Duration(minutes: minAgo)).toUtc().toIso8601String(),
    'readAt': read ? DateTime.now().toUtc().toIso8601String() : null,
  });
  final screens = <String, Widget Function()>{
    'privacy': () => const TermsScreen(),
    'terms': () => const TermsScreen(tab: 1),
    'notice_cards': () => Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          NoticeCard(notice('PROTECTION_OFF')),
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
    'login': () => const LoginScreen(email: 'parent@example.com'),
    'forgot_password': () => const ForgotPasswordScreen(),
    'link_expired': () => const LinkExpiredScreen(email: 'parent@example.com'),
    'password_changed': () => const PasswordChangedScreen(email: 'parent@example.com'),
    'child_hi': () => const ChildHiScreen(link),
    'protect': () => const ProtectScreen(link),
    'childmode_home': () => const ChildReadyScreen.childMode(kid),
    'childmode_shop': () => const ChildReadyScreen.childMode(kid, startTab: 1),
    'child_home': () => const ChildReadyScreen(link),
    'child_time': () => const ChildReadyScreen(link, startTab: 1),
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
            'minutesLeft': 135,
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
}
